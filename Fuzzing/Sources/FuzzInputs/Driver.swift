import Foundation

/// SwiftPM renames executable entry points. Hand the arguments to the instrumented runtime explicitly.
package func runFuzzer(_ callback: @convention(c) (UnsafeRawPointer?, Int) -> CInt) {
    #if GRAPH_FUZZING
        var argc = CommandLine.argc
        var argv = CommandLine.unsafeArgv
        exit(runFuzzerDriver(&argc, &argv, callback))
    #else
        // Ordinary SwiftPM builds can replay a file without linking the libFuzzer runtime.
        guard CommandLine.arguments.count == 2 else { fatalError("Supply one input file or use Fuzzing/run for instrumentation") }
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        do {
            let data = try Data(contentsOf: url)
            exit(data.withUnsafeBytes { callback($0.baseAddress, $0.count) })
        } catch { fatalError("Cannot read input: \(error)") }
    #endif
}

#if GRAPH_FUZZING
    @_silgen_name("LLVMFuzzerRunDriver")
    private func runFuzzerDriver(
        _ argc: UnsafeMutablePointer<CInt>,
        _ argv: UnsafeMutablePointer<UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>>,
        _ callback: @convention(c) (UnsafeRawPointer?, Int) -> CInt
    ) -> CInt
#endif
