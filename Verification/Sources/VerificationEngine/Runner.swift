import Foundation

private struct ReportCases: Decodable {
    let findings: [Record]
    let discoveries: [NamedCase]
}

private struct CaseKey: Hashable {
    let op: String
    let input: JSON
}

private func printObservation(_ observation: Observation, for input: JSON) {
    print("  input   \(input.text)")
    print("  output  \(observation.output?.text ?? "(worker returned no output)")")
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
    jobSummary: URL? = nil,
    execute: Evaluate<JSON>? = nil,
    loadSuite: (Data) throws -> VerificationSuite = VerificationSuite.record(from:)
) throws -> Int32 {
    if options.help {
        print(Options.help(command: replayCommand))
        return 0
    }
    func url(_ path: String) -> URL { URL(fileURLWithPath: path, relativeTo: directory).standardizedFileURL }
    let corpus = url(options.corpus)
    var registry = installed
    var records: [NamedCase] = []
    func include(_ suite: VerificationSuite, source: String) throws {
        for scenario in suite.scenarios { try registry.register(scenario) }
        guard !options.generateOnly else { return }
        records += suite.cases.map { sample in
            NamedCase(name: sample.name.isEmpty ? source : "\(source) · \(sample.name)", record: sample.record)
        }
    }
    func load(_ data: Data) throws -> VerificationSuite {
        if let report = try? JSONDecoder().decode(ReportCases.self, from: data) {
            let failures = report.findings.map { NamedCase(name: "finding · " + $0.operation, record: $0) }
            return VerificationSuite(cases: failures + report.discoveries)
        }
        return try loadSuite(data)
    }
    if options.replay == "-" {
        do { try include(load(FileHandle.standardInput.readDataToEndOfFile()), source: "stdin") } catch {
            throw Usage("invalid case document in stdin: \(error)")
        }
    } else {
        let paths =
            try options.replay.map { try files(at: url($0), required: true) }
            ?? ((caseDirectories + options.casePaths.map(url)).flatMap { try files(at: $0, required: true) } + files(at: corpus, required: false))
        var loaded: Set<URL> = []
        for path in paths where loaded.insert(path.resolvingSymlinksInPath()).inserted {
            do { try include(load(Data(contentsOf: path)), source: path.lastPathComponent) } catch {
                throw Usage("invalid case document \(path.path): \(error)")
            }
        }
    }
    if options.replaysOnly || options.listCases {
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
    let reportDir = options.reportDir.map(url) ?? (options.replaysOnly ? corpus.appendingPathComponent("replay") : corpus)
    let externalProbe = options.probe.map(url)
    let probe = Probe(binary: externalProbe ?? binary, timeout: .milliseconds(options.timeoutMilliseconds))
    let perform = execute ?? probe.evaluate
    func evaluate(_ op: String, _ input: JSON) throws -> Observation {
        guard let scenario = registry[op] else { throw Usage("unknown scenario \(op)") }
        let response = try perform(scenario.workerOperation, input)
        if response.issue != nil { return response }
        guard let output = response.output else { throw Usage("missing worker output for \(op)") }
        return try Observation(output: output, issue: scenario.violation(input, output))
    }
    var report = Report(
        root: directory.deletingLastPathComponent(),
        registry: registry,
        replayCommand: replayCommand,
        probeOverride: externalProbe,
        timeoutMilliseconds: options.timeoutMilliseconds,
        jobSummary: jobSummary
    )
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
        if let filter = options.caseFilter, name.range(of: filter, options: .caseInsensitive) == nil { continue }
        let input: JSON
        do { input = try scenario.canonicalInput(record.input) } catch { throw Usage("invalid input for \(op) in \(name): \(error)") }
        guard seen.insert(CaseKey(op: op, input: input)).inserted else { continue }
        if options.listCases {
            print("\(op)  \(name)")
            continue
        }
        let observation = try evaluate(op, input)
        rows[op]!.recordReplay(name, issue: observation.issue)
        if options.verbosity != .quiet {
            print("\(observation.issue == nil ? "PASS" : "FAIL") \(op) · \(name)")
            if options.verbosity == .verbose { printObservation(observation, for: input) }
        }
        if let issue = observation.issue {
            known[op, default: []].insert(issue.rule)
            _ = try report.record(op, input, observation, origin: name, seed: record.seed, evaluate: evaluate)
        }
    }
    if options.listCases {
        if seen.isEmpty, options.caseFilter != nil { throw Usage("no fixed cases match the selected name and scenarios") }
        return 0
    }
    var seed: UInt64?
    if options.replaysOnly {
        rows = rows.filter { $0.value.replays > 0 }
        if rows.isEmpty { throw Usage("no replay cases match the selected scenarios and case name") }
    } else {
        let runSeed = options.seed ?? UInt64.random(in: .min ... .max)
        seed = runSeed
        print("Seed \(runSeed) · \(ops.count) scenarios · \(options.examples) generated inputs each")
        for op in ops {
            guard let scenario = registry[op] else { throw Usage("unknown scenario \(op)") }
            var rng = Generator(state: runSeed ^ fingerprint(op.utf8))
            var extra = Generator(state: runSeed ^ fingerprint(op.utf8) ^ 0xD1B5_4A32_D192_ED03)
            var found = Set<String>()
            var revisited = false
            var stopped = Set<String>()
            for i in 0 ..< options.examples {
                let input = try rows[op]!.discovery.select(scenario, candidates: options.candidates, rng: &rng, extra: &extra)
                let observation = try evaluate(op, input)
                rows[op]!.recordGenerated(issue: observation.issue)
                if options.verbosity == .verbose {
                    let result = observation.issue.map { "FAIL · " + $0.rule } ?? "PASS"
                    print("\(result) \(op) #\(i + 1)")
                    printObservation(observation, for: input)
                }
                guard let issue = observation.issue else { continue }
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
            if options.verbosity != .quiet, let row = rows[op] {
                print("\(row.failed ? "FAIL" : "PASS") \(op) · \(row.replays) replayed · \(row.generated) generated · \(row.failureCount) failed")
            }
        }
    }
    let ordered = ops.compactMap { rows[$0] }
    try report.write(reportDir, seed: seed, rows: ordered, candidates: options.candidates)
    let failed = ordered.filter(\.failed)
    let failures = "\(failed.count) failing \(failed.count == 1 ? "scenario" : "scenarios")"
    print("\(RunTotals(ordered).description) · \(failures)" + (failed.isEmpty ? "" : " · " + failed.map(\.operation).joined(separator: ", ")))
    return failed.isEmpty ? 0 : 1
}
