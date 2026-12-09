import Foundation
import VerificationModel

#if canImport(Darwin)
    import Darwin
#else
    import Glibc
#endif

/// Keep one isolated worker per active strategy. Each line is a complete request or response.
final class Probe {
    let binary: URL
    let timeout: Duration
    private var child: Process?
    private var writer: FileHandle?
    private var reader: FileHandle?
    private var diagnostics: FileHandle?
    private var current = ""

    init(binary: URL, timeout: Duration = .seconds(3)) {
        self.binary = binary
        self.timeout = timeout
        signal(SIGPIPE, SIG_IGN)
    }

    deinit { stop() }

    private func stop() {
        try? writer?.close()
        if let child {
            if child.isRunning { kill(child.processIdentifier, SIGKILL) }
            child.waitUntilExit()
        }
        try? reader?.close()
        try? diagnostics?.close()
        child = nil
        writer = nil
        reader = nil
        diagnostics = nil
    }

    private func start(_ operation: String) throws {
        if current == operation && child?.isRunning == true { return }
        stop()
        let process = Process()
        let input = Pipe()
        let output = Pipe()
        process.executableURL = binary
        process.arguments = [operation, "--stream"]
        var environment = ProcessInfo.processInfo.environment
        environment["SWIFT_DETERMINISTIC_HASHING"] = "1"
        environment["SWIFT_BACKTRACE"] = "disable"
        process.environment = environment
        process.standardInput = input
        process.standardOutput = output
        // A crashing worker can fill a stderr pipe before it closes stdout.
        // An unlinked temporary file lets the child finish and preserves its diagnostics.
        var template = Array(FileManager.default.temporaryDirectory.appendingPathComponent("graph-probe-XXXXXX").path.utf8CString)
        let fd = mkstemp(&template)
        guard fd >= 0 else { throw WorkerFailure("could not create the probe diagnostics file") }
        unlink(template)
        let errors = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        process.standardError = errors
        try process.run()
        current = operation
        child = process
        writer = input.fileHandleForWriting
        reader = output.fileHandleForReading
        diagnostics = errors
    }

    func evaluate(_ op: String, _ input: Input) throws -> Observation {
        try start(op)
        let deadline = ContinuousClock.now.advanced(by: timeout)
        do {
            var request = try encoded(input)
            request.append(10)
            try writer!.write(contentsOf: request)
            var response = Data()
            var bytes = [UInt8](repeating: 0, count: 16384)
            let fd = reader!.fileDescriptor
            while true {
                let left = ContinuousClock.now.duration(to: deadline).components
                let ms = left.seconds * 1000 + left.attoseconds / 1_000_000_000_000_000
                guard ms >= 0 else { throw WorkerFailure("Swift query timed out") }
                var item = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
                let ready = poll(&item, 1, Int32(ms + 1))
                if ready < 0 && errno == EINTR { continue }
                guard ready > 0 else { throw WorkerFailure(ready == 0 ? "Swift query timed out" : "probe pipe failed") }
                let n = read(fd, &bytes, bytes.count)
                if n < 0 && errno == EINTR { continue }
                guard n > 0 else { throw WorkerFailure("Swift probe closed its output before completing the query") }
                response.append(contentsOf: bytes.prefix(n))
                if bytes[n - 1] == 10 { break }
            }
            let output: JSON
            do { output = try JSONDecoder().decode(JSON.self, from: response) } catch { throw WorkerFailure("Swift probe returned invalid JSON") }
            return Observation(output: output, issue: violation(op, input, output))
        } catch {
            var reason = String(describing: error)
            if let child, !child.isRunning { reason += " (status \(child.terminationStatus))" }
            var witness: [String: JSON] = [:]
            if let diagnostics, let size = try? diagnostics.seekToEnd(), size > 0 {
                try? diagnostics.seek(toOffset: size - min(size, 4096))
                if let tail = try? diagnostics.read(upToCount: 4096) {
                    witness["probe stderr (last 4 KiB)"] = .string(String(decoding: tail, as: UTF8.self))
                }
            }
            stop()
            return Observation(
                output: nil,
                issue: Issue(
                    rule: "probe did not complete",
                    expected: .string("a completed Swift query"),
                    actual: .string(reason),
                    witness: witness,
                    process: true
                )
            )
        }
    }
}
private struct WorkerFailure: Error, CustomStringConvertible {
    let description: String
    init(_ reason: String) { description = reason }
}
