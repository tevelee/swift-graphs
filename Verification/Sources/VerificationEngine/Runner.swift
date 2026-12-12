import Foundation

package struct Options {
    var only: Set<String> = []
    var examples = 64
    var seed: UInt64?
    var corpus = "results"
    var casePaths: [String] = []
    var reportDir, replay, probe: String?
    var list = false, help = false
    package init(_ arguments: [String]) throws {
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
                    only.insert(selector)
                case "--examples":
                    guard let n = try Int(value()), n > 0 else { throw Usage("--examples requires a positive integer") }
                    examples = n
                case "--seed":
                    guard let s = try UInt64(value()) else { throw Usage("--seed requires an unsigned 64-bit integer") }
                    seed = s
                case "--cases": casePaths.append(try value())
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
    let input: JSON
}

private func files(at path: URL, required: Bool) throws -> [URL] {
    let url = path.resolvingSymlinksInPath()
    var directory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: url.path, isDirectory: &directory) else {
        if required { throw Usage("missing replay path \(url.path)") }
        return []
    }
    if !directory.boolValue { return [url] }
    return try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }
}

package func run(
    _ options: Options,
    directory: URL,
    binary: URL,
    registry installed: ScenarioRegistry,
    caseDirectories: [URL] = [],
    replayCommand: String = "verifier",
    execute: Evaluate<JSON>? = nil,
    loadSuite: (Data) throws -> VerificationSuite = VerificationSuite.record(from:)
) throws -> Int32 {
    if options.help {
        print(
            "\(replayCommand) [--list] [--only FAMILY|OPERATION|SCENARIO] [--examples N] [--seed N] [--cases FILE|DIR] [--corpus DIR] [--report-dir DIR] [--replay FILE|DIR|-] [--probe EXECUTABLE]"
        )
        return 0
    }
    func url(_ path: String) -> URL { URL(fileURLWithPath: path, relativeTo: directory).standardizedFileURL }
    let corpus = url(options.corpus)
    var registry = installed
    var records: [NamedCase] = []
    func include(_ suite: VerificationSuite, source: String) throws {
        for scenario in suite.scenarios { try registry.register(scenario) }
        records += suite.cases.map { sample in
            NamedCase(name: sample.name.isEmpty ? source : "\(source) · \(sample.name)", record: sample.record)
        }
    }
    if options.replay == "-" {
        do { try include(loadSuite(FileHandle.standardInput.readDataToEndOfFile()), source: "stdin") } catch {
            throw Usage("invalid case document in stdin: \(error)")
        }
    } else {
        let paths =
            try options.replay.map { try files(at: url($0), required: true) }
            ?? ((caseDirectories + options.casePaths.map(url)).flatMap { try files(at: $0, required: true) } + files(at: corpus, required: false))
        var loaded: Set<URL> = []
        for path in paths where loaded.insert(path.resolvingSymlinksInPath()).inserted {
            do { try include(loadSuite(Data(contentsOf: path)), source: path.lastPathComponent) } catch {
                throw Usage("invalid case document \(path.path): \(error)")
            }
        }
    }
    if options.replay != nil {
        for sample in records {
            let record = sample.record
            if registry[record.operation] == nil, let id = record.replayFallback, let base = registry[id] {
                try registry.register(base.replaying(as: record.operation))
            }
        }
    }
    let ops = try registry.select(options.only)
    if options.list {
        print(ops.joined(separator: "\n"))
        return 0
    }
    let reportDir = options.reportDir.map(url) ?? (options.replay == nil ? corpus : corpus.appendingPathComponent("replay"))
    let externalProbe = options.probe.map(url)
    let probe = Probe(binary: externalProbe ?? binary)
    let perform = execute ?? probe.evaluate
    func evaluate(_ op: String, _ input: JSON) throws -> Observation {
        guard let scenario = registry[op] else { throw Usage("unknown scenario \(op)") }
        let response = try perform(scenario.workerOperation, input)
        if response.issue != nil { return response }
        guard let output = response.output else { throw Usage("missing worker output for \(op)") }
        return try Observation(output: output, issue: scenario.violation(input, output))
    }
    var report = Report(root: directory.deletingLastPathComponent(), registry: registry, replayCommand: replayCommand, probeOverride: externalProbe)
    var rows = Dictionary(uniqueKeysWithValues: ops.map { ($0, Row(operation: $0)) })
    var known: [String: Set<String>] = [:]
    var seen = Set<CaseKey>()
    for sample in records {
        let (name, record) = (sample.name, sample.record)
        guard record.version == 1,
            let scenario = registry[record.operation] ?? record.replayFallback.flatMap({ registry[$0] })
        else { throw Usage("unsupported corpus record for \(record.operation) in \(name)") }
        let op = scenario.id
        guard rows[op] != nil else { continue }
        let input: JSON
        do { input = try scenario.canonicalInput(record.input) } catch { throw Usage("invalid input for \(op) in \(name): \(error)") }
        guard seen.insert(CaseKey(op: op, input: input)).inserted else { continue }
        rows[op]!.replays += 1
        let observation = try evaluate(op, input)
        if let issue = observation.issue {
            rows[op]!.failed = true
            known[op, default: []].insert(issue.rule)
            _ = try report.record(op, input, observation, origin: name, seed: record.seed, evaluate: evaluate)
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
        print("Seed \(runSeed) · \(ops.count) scenarios · \(options.examples) generated inputs each")
        for op in ops {
            guard let scenario = registry[op] else { throw Usage("unknown scenario \(op)") }
            var rng = Generator(state: runSeed ^ fingerprint(op.utf8))
            var found = Set<String>()
            var revisited = false
            var stopped = Set<String>()
            for i in 0 ..< options.examples {
                let input = try scenario.generate(&rng)
                let observation = try evaluate(op, input)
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
                let simplified = try scenario.simplify(input, observation, evaluate: evaluate)
                let reduced = try report.record(
                    op,
                    simplified.input,
                    simplified.observation,
                    origin: "generated example \(i+1)",
                    seed: runSeed,
                    evaluate: evaluate
                )
                report.reductions += simplified.probes
                if seen.insert(CaseKey(op: op, input: reduced.input)).inserted {
                    try FileManager.default.createDirectory(at: corpus, withIntermediateDirectories: true)
                    let record = Record(
                        operation: op,
                        input: reduced.input,
                        replayFallback: scenario.replayFallback,
                        seed: runSeed,
                        failure: issue.rule,
                        output: reduced.observation.output
                    )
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
    print("\(failed.count) failing scenarios" + (failed.isEmpty ? "" : " · " + failed.map(\.operation).joined(separator: ", ")))
    return failed.isEmpty ? 0 : 1
}
