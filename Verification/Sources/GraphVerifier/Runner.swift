import Foundation
import VerificationModel

struct Options {
    var only: Set<String> = []
    var examples = 64
    var seed: UInt64?
    var corpus = "results"
    var reportDir, replay, probe: String?
    var list = false, help = false
    init(_ arguments: [String]) throws {
        var iterator = arguments.makeIterator()
        while let option = iterator.next() {
            func value() throws -> String {
                guard let next = iterator.next() else { throw Usage("\(option) needs a value") }
                return next
            }
            switch option {
                case "--list": list = true
                case "--help", "-h": help = true
                case "--only":
                    let selector = try value()
                    guard operations.contains(selector) || families[selector] != nil else { throw Usage("unknown selector \(selector)") }
                    only.insert(selector)
                case "--examples":
                    guard let n = try Int(value()), n > 0 else { throw Usage("--examples requires a positive integer") }
                    examples = n
                case "--seed":
                    guard let s = try UInt64(value()) else { throw Usage("--seed requires an unsigned 64-bit integer") }
                    seed = s
                case "--corpus": corpus = try value()
                case "--report-dir": reportDir = try value()
                case "--replay": replay = try value()
                case "--probe": probe = try value()
                default: throw Usage("unknown option \(option); see --help")
            }
        }
    }
}

private struct CaseKey: Hashable {
    let op: String
    let input: Input
}

private func files(at url: URL, required: Bool) throws -> [URL] {
    var directory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: url.path, isDirectory: &directory) else {
        if required { throw Usage("missing replay path \(url.path)") }
        return []
    }
    if !directory.boolValue { return [url] }
    return try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }
}

func run(_ options: Options, directory: URL, binary: URL) throws -> Int32 {
    if options.help {
        print(
            "Verification/run [--list] [--only FAMILY|OPERATION] [--examples N] [--seed N] [--corpus DIR] [--report-dir DIR] [--replay FILE|DIR|-] [--probe EXECUTABLE]"
        )
        return 0
    }
    let ops = operations.filter { op in options.only.isEmpty || options.only.contains(op) || options.only.contains(String(op.prefix { $0 != "/" })) }
    if options.list {
        print(ops.joined(separator: "\n"))
        return 0
    }
    func url(_ path: String) -> URL { URL(fileURLWithPath: path, relativeTo: directory).standardizedFileURL }
    let corpus = url(options.corpus)
    let reportDir = options.reportDir.map(url) ?? (options.replay == nil ? corpus : corpus.appendingPathComponent("replay"))
    let externalProbe = options.probe.map(url)
    let probe = Probe(binary: externalProbe ?? binary)
    var report = Report(root: directory.deletingLastPathComponent(), probeOverride: externalProbe)
    var rows = Dictionary(uniqueKeysWithValues: ops.map { ($0, Row(operation: $0)) })
    var known: [String: Set<String>] = [:]
    var seen = Set<CaseKey>()
    var records: [(String, Record)] = []
    if options.replay == "-" {
        records = [("stdin", try JSONDecoder().decode(Record.self, from: FileHandle.standardInput.readDataToEndOfFile()))]
    } else {
        let paths =
            try options.replay.map { try files(at: url($0), required: true) }
            ?? (files(at: directory.appendingPathComponent("Corpus"), required: true) + files(at: corpus, required: false))
        for path in paths {
            do { records.append((path.lastPathComponent, try JSONDecoder().decode(Record.self, from: Data(contentsOf: path)))) } catch {
                throw Usage("invalid corpus record \(path.path): \(error)")
            }
        }
    }
    for (name, record) in records {
        let op = record.operation
        guard record.version == 1, operations.contains(op) else { throw Usage("unsupported corpus record in \(name)") }
        guard rows[op] != nil, seen.insert(CaseKey(op: op, input: record.input)).inserted else { continue }
        try record.input.validate(for: op)
        rows[op]!.replays += 1
        let observation = try probe.evaluate(op, record.input)
        if let issue = observation.issue {
            rows[op]!.failed = true
            known[op, default: []].insert(issue.rule)
            _ = try report.record(op, record.input, observation, origin: name, seed: record.seed, evaluate: probe.evaluate)
        } else {
            print("REPLAY PASS \(op) \(name)")
        }
    }
    var seed: UInt64?
    if options.replay != nil {
        rows = rows.filter { $0.value.replays > 0 }
        if rows.isEmpty { throw Usage("no replay cases match the selected operations") }
    } else {
        let runSeed = options.seed ?? UInt64.random(in: .min ... .max)
        seed = runSeed
        print("Seed \(runSeed) · \(ops.count) strategies · \(options.examples) generated inputs each")
        for op in ops {
            var rng = Generator(state: runSeed ^ fingerprint(op.utf8))
            var found = Set<String>()
            var revisited = false
            var stopped = Set<String>()
            for i in 0 ..< options.examples {
                let input = rng.graph(op)
                let observation = try probe.evaluate(op, input)
                rows[op]!.generated += 1
                guard let issue = observation.issue else { continue }
                rows[op]!.failed = true
                if issue.process {
                    if !stopped.insert(issue.actual.text).inserted { continue }
                } else if known[op]?.contains(issue.rule) == true {
                    if i < options.examples - options.examples / 4 || revisited { continue }
                    revisited = true
                } else if !found.insert(issue.rule).inserted {
                    continue
                }
                let simplified = try simplifyValues(op, input, observation, evaluate: probe.evaluate)
                let reduced = try report.record(
                    op,
                    simplified.input,
                    simplified.observation,
                    origin: "generated example \(i+1)",
                    seed: runSeed,
                    evaluate: probe.evaluate
                )
                report.reductions += simplified.probes
                if seen.insert(CaseKey(op: op, input: reduced.input)).inserted {
                    try FileManager.default.createDirectory(at: corpus, withIntermediateDirectories: true)
                    let record = Record(operation: op, input: reduced.input, seed: runSeed, failure: issue.rule, output: reduced.observation.output)
                    let digest = fingerprint(try encoded(Record(operation: op, input: reduced.input)))
                    let name = op.replacingOccurrences(of: "/", with: "-") + "-" + String(digest, radix: 16)
                    var file = corpus.appendingPathComponent(name + ".json")
                    var suffix = 0
                    while FileManager.default.fileExists(atPath: file.path) {
                        suffix += 1
                        file = corpus.appendingPathComponent("\(name)-\(suffix).json")
                    }
                    try encoded(record, pretty: true).write(to: file, options: .atomic)
                }
                if issue.process && issue.actual.text.contains("timed out") { break }
            }
            print("CHECKED \(op) (\(rows[op]!.generated) generated inputs)")
        }
    }
    let ordered = ops.compactMap { rows[$0] }
    try report.write(reportDir, seed: seed, rows: ordered)
    let failed = ordered.filter(\.failed)
    print("\(failed.count) failing strategies" + (failed.isEmpty ? "" : " · " + failed.map(\.operation).joined(separator: ", ")))
    return failed.isEmpty ? 0 : 1
}

/// Simplify generated scalar data before deletion minimization. Replays always start from their saved values.
private func simplifyValues(_ op: String, _ input: Input, _ original: Observation, evaluate: Evaluate) throws -> Reduction {
    var result = Reduction(input: input, observation: original)
    guard let issue = original.issue, !issue.process else { return result }
    func attempt(_ candidate: Input) throws {
        guard candidate != result.input && result.probes < 96 else { return }
        if informed.contains(op) || gridPaths.contains(op), (try? candidate.validate(for: op)) == nil { return }
        if ["distance/johnson", "distance/bellmanFord", "distance/spfa", "distance/floydWarshall", "flow/minCost"].contains(op),
            candidate.vertices.contains(where: { candidate.distances(from: $0, arcs: candidate.edges).negativeCycle })
        {
            return
        }
        result.probes += 1
        let observed = try evaluate(op, candidate)
        if let other = observed.issue, other.rule == issue.rule, other.pair == issue.pair,
            (other.expected == .null) == (issue.expected == .null), (other.actual == .null) == (issue.actual == .null)
        {
            result.input = candidate
            result.observation = observed
        }
    }
    var candidate = result.input
    candidate.parameter = 0
    try attempt(candidate)
    candidate = result.input
    candidate.order = Array(input.vertices)
    try attempt(candidate)
    for key in [\Input.sources, \Input.goals] {
        for i in (result.input[keyPath: key] ?? []).indices.reversed() {
            candidate = result.input
            candidate[keyPath: key]?.remove(at: i)
            try attempt(candidate)
        }
    }
    for i in (input.heuristic ?? []).indices {
        candidate = result.input
        candidate.heuristic?[i] = 0
        try attempt(candidate)
    }
    for i in input.edges.indices {
        for key in [\Arc.weight, \Arc.capacity] {
            let value = result.input.edges[i][keyPath: key]
            for simpler in [0, value.signum(), value / 2] where simpler.magnitude < result.input.edges[i][keyPath: key].magnitude {
                candidate = result.input
                candidate.edges[i][keyPath: key] = simpler
                try attempt(candidate)
            }
        }
    }
    return result
}
