import Foundation

struct Origin: Codable {
    let origin: String
    let seed: UInt64?
    let metrics: [String: Int]
    let probes: Int
    let reduction: String

    private enum CodingKeys: String, CodingKey {
        case origin, seed, metrics, probes, reduction
    }

    /// Keep domain metrics available at the original report keys and together under metrics.
    func encode(to encoder: Encoder) throws {
        try metrics.filter { CodingKeys(rawValue: $0.key) == nil }.encode(to: encoder)
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(origin, forKey: .origin)
        try fields.encodeIfPresent(seed, forKey: .seed)
        try fields.encode(metrics, forKey: .metrics)
        try fields.encode(probes, forKey: .probes)
        try fields.encode(reduction, forKey: .reduction)
    }

}

struct Comparison: Codable {
    let operation, outcome: String
    let output, expected, actual: JSON?
}

package struct Location: Codable {
    let file: String
    let line: Int
    let note: String
    package init(file: String, line: Int, note: String) {
        self.file = file
        self.line = line
        self.note = note
    }

    var description: String { "\(file):\(line)" }
}

struct Finding: Codable {
    var version = 1
    let operation: String
    let replayFallback: String?
    let input: JSON
    let rule: String
    let expected, actual: JSON
    let witness: [String: JSON]
    let context: [String: JSON]
    let summary, query: String?
    let details: [String]
    let checker: String?
    let inspect, probe: Location?
    let comparisons: [Comparison]
    var origins: [Origin]
    let output: JSON?

    fileprivate enum CodingKeys: String, CodingKey {
        case version, operation, replayFallback, input, rule, expected, actual, witness, context, summary, query, details
        case checker, inspect, probe, comparisons, origins, output
    }

}

/// Earlier report consumers read domain-specific context at the top level.
private struct ReportedFinding: Encodable {
    let finding: Finding

    func encode(to encoder: Encoder) throws {
        try finding.context.filter { Finding.CodingKeys(rawValue: $0.key) == nil }.encode(to: encoder)
        try finding.encode(to: encoder)
    }
}

/// Optional, domain-specific evidence for a failed scenario.
package struct Presentation<Sample> {
    package let summary: String?
    package let query: String?
    package let details: [String]
    package let comparisons: [(operation: String, input: Sample)]
    package let inspect, probe: Location?

    package init(
        summary: String? = nil,
        query: String? = nil,
        details: [String] = [],
        comparisons: [(operation: String, input: Sample)] = [],
        inspect: Location? = nil,
        probe: Location? = nil
    ) {
        self.summary = summary
        self.query = query
        self.details = details
        self.comparisons = comparisons
        self.inspect = inspect
        self.probe = probe
    }
}

struct Row: Codable {
    let operation: String
    var replays = 0, generated = 0
    var failed = false
}

struct Report {
    let root: URL
    let registry: ScenarioRegistry
    var replayCommand = "verifier"
    var probeOverride: URL? = nil
    var findings: [Finding] = []
    var reductions = 0

    mutating func record(_ op: String, _ input: JSON, _ failure: Observation, origin: String, seed: UInt64?, evaluate: Evaluate<JSON>) throws -> Reduction<JSON>
    {
        guard let scenario = registry[op] else { throw Usage("unknown operation \(op)") }
        let reduced = try scenario.reduce(input, failure, evaluate: evaluate)
        let g = reduced.input
        guard let issue = reduced.observation.issue else {
            throw Usage("reducer for \(op) returned a passing input")
        }
        reductions += reduced.probes
        let source = Origin(origin: origin, seed: seed, metrics: try scenario.metrics(input), probes: reduced.probes, reduction: reduced.status)
        if let i = findings.firstIndex(where: { $0.operation == op && $0.input == g && $0.rule == issue.rule && $0.actual == issue.actual }) {
            findings[i].origins.append(source)
            return reduced
        }
        let presentation = try scenario.present(g, issue, root: root)
        let peers = issue.process ? [] : presentation.comparisons
        let comparisons = try peers.compactMap { peer, sample -> Comparison? in
            guard let registered = registry[peer], let input = try? registered.canonicalInput(sample) else { return nil }
            let observed = try evaluate(peer, input)
            return Comparison(
                operation: peer,
                outcome: observed.issue?.rule ?? "passed its contract",
                output: observed.output,
                expected: observed.issue?.expected,
                actual: observed.issue?.actual
            )
        }
        let rootPrefix = root.standardizedFileURL.path + "/"
        let checker = issue.checker.map { path in
            path.hasPrefix(rootPrefix) ? String(path.dropFirst(rootPrefix.count)) : path
        }
        findings.append(
            Finding(
                operation: op,
                replayFallback: scenario.replayFallback,
                input: g,
                rule: issue.rule,
                expected: issue.expected,
                actual: issue.actual,
                witness: issue.witness,
                context: issue.context,
                summary: presentation.summary,
                query: presentation.query,
                details: presentation.details,
                checker: checker,
                inspect: presentation.inspect,
                probe: presentation.probe,
                comparisons: comparisons,
                origins: [source],
                output: reduced.observation.output
            )
        )
        print("FAIL \(op) · \(issue.rule) · expected \(issue.expected.text) · actual \(issue.actual.text)")
        return reduced
    }

    func write(_ directory: URL, seed: UInt64?, rows: [Row], environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        struct Document: Encodable {
            let revision, timestamp: String
            let seed: UInt64?
            let environment: [String: String]
            let operations: [Row]
            let findings: [ReportedFinding]
        }
        func metadata(_ args: [String]) -> String? {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = args
            process.currentDirectoryURL = root
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) : nil
        }
        let fm = FileManager.default
        let env = environment
        let detail = directory.appendingPathComponent("report")
        try fm.createDirectory(at: detail, withIntermediateDirectories: true)
        var rev = metadata(["git", "rev-parse", "HEAD"]) ?? "unavailable"
        if let dirty = metadata(["git", "status", "--porcelain", "--", "Sources", "Package*.swift"]), !dirty.isEmpty { rev += " (local library changes)" }
        let swift = metadata(["swift", "--version"])?.components(separatedBy: "\n").first ?? "unavailable"
        let date = ISO8601DateFormatter().string(from: Date())
        let sorted = findings.sorted { ($0.operation, $0.rule) < ($1.operation, $1.rule) }
        var toolchain = ["swift": swift]
        if let probeOverride { toolchain["externalProbe"] = probeOverride.path }
        let doc = Document(revision: rev, timestamp: date, seed: seed, environment: toolchain, operations: rows, findings: sorted.map(ReportedFinding.init))
        try encoded(doc, pretty: true).write(to: detail.appendingPathComponent("findings.json"), options: .atomic)
        func sourceLink(_ path: String) -> String {
            let parts = path.split(separator: ":")
            guard parts.count == 2, !parts[0].hasPrefix("/") else { return path }
            if let server = env["GITHUB_SERVER_URL"], let repo = env["GITHUB_REPOSITORY"], let sha = env["GITHUB_SHA"] {
                return "[\(path)](\(server)/\(repo)/blob/\(sha)/\(parts[0])#L\(parts[1]))"
            }
            var base = directory.standardizedFileURL.pathComponents
            var dest = root.appendingPathComponent(String(parts[0])).standardizedFileURL.pathComponents
            while let first = base.first, dest.first == first {
                base.removeFirst()
                dest.removeFirst()
            }
            let relative = (Array(repeating: "..", count: base.count) + dest).joined(separator: "/")
            return "[\(path)](<\(relative)>)"
        }
        let failed = rows.filter(\.failed).count
        let totals = "\(rows.reduce(0){$0+$1.replays}) case replays · \(rows.reduce(0){$0+$1.generated}) generated inputs · \(reductions) reduction probes"
        var lines = [
            "# Algorithm verification", "", "\(failed) of \(rows.count) scenarios failed. \(sorted.count) distinct failing examples.", "",
            totals + (seed.map { " · generation seed `\($0)`." } ?? "."), "",
            (probeOverride == nil ? "Library revision" : "Verifier checkout") + " `\(rev)`. \(swift). Reported \(date).",
        ]
        if let probeOverride { lines += ["", "External probe `\(probeOverride.path)`."] }
        for f in sorted {
            let g = f.input
            lines += ["", "## \(f.operation) — \(f.rule)", "", f.summary ?? "Input · `\(g.text)`"]
            if let query = f.query { lines += ["", "Query · \(query)"] }
            lines += ["", "| Expected | Actual |", "|---|---|", "| `\(f.expected.text)` | `\(f.actual.text)` |", ""]
            for detail in f.details { lines.append("- \(detail)") }
            for (key, value) in f.witness.sorted(by: { $0.key < $1.key }) { lines.append("- \(key) · `\(value.text)`") }
            for peer in f.comparisons { lines.append("- Same query with `\(peer.operation)` · \(peer.outcome)") }
            if let checker = f.checker { lines.append("- Failing check · " + sourceLink(checker)) }
            if let location = f.inspect ?? f.probe { lines.append("- \(location.note) " + sourceLink(location.description)) }
            for source in f.origins {
                let metrics = source.metrics.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
                let size = metrics.isEmpty ? "" : " (" + metrics + ")"
                lines.append("- From `\(source.origin)`\(size) · \(source.reduction)")
            }
            let record = Record(operation: f.operation, input: g, replayFallback: f.replayFallback)
            let replay = String(decoding: try encoded(record), as: UTF8.self)
            let probeArgument = probeOverride.map { " --probe '" + $0.path.replacingOccurrences(of: "'", with: "'\\''") + "'" } ?? ""
            lines += ["", "Replay from the repository root.", "", "```sh", "\(replayCommand)\(probeArgument) --replay - <<'JSON'", replay, "JSON", "```"]
        }
        lines += ["", "## Scenarios", "", "| Scenario | Replays | Generated | Outcome |", "|---|---:|---:|---|"]
        for r in rows { lines.append("| `\(r.operation)` | \(r.replays) | \(r.generated) | \(r.failed ? "failed" : "passed") |") }
        let markdown = lines.joined(separator: "\n") + "\n"
        try Data(markdown.utf8).write(to: directory.appendingPathComponent("summary.md"), options: .atomic)
        if let path = env["GITHUB_STEP_SUMMARY"] {
            if !fm.fileExists(atPath: path) { fm.createFile(atPath: path, contents: nil) }
            let handle = try FileHandle(forWritingTo: URL(fileURLWithPath: path))
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(
                contentsOf: Data((markdown.utf8.count < 980000 ? markdown : "\(totals). Full report in the uploaded verification artifact.\n").utf8)
            )
        }
        print("Report \(directory.appendingPathComponent("summary.md").path)")
    }
}
