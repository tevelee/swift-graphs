import Foundation
import Testing

@testable import VerificationEngine

private func scenario(_ id: String, replayFallback: String? = nil) -> VerificationScenario {
    VerificationScenario(
        id,
        input: Int.self,
        replayFallback: replayFallback,
        generate: { _ in 2 },
        check: { sample, output in try require(.integer(sample) == output, "wrong value", sample, output) }
    )
}

private func withTemporaryDirectory(_ body: (URL) throws -> Void) throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    try body(directory)
}

@Test func suiteCasesCarryNamesAndRespectSelectorsInDiscoveryAndReplay() throws {
    let base = scenario("number/echo")
    let child = scenario("number/echo/small", replayFallback: base.id)
    let registry = try ScenarioRegistry([base, scenario("text/echo")])
    let suite = VerificationSuite(
        cases: [
            NamedCase(name: "zero follows zero", record: Record(operation: child.id, input: .integer(0))),
            NamedCase(name: "same input", record: Record(operation: child.id, input: .integer(0))),
            NamedCase(name: "other operation", record: Record(operation: "text/echo", input: .integer(7))),
        ],
        scenarios: [child]
    )
    try withTemporaryDirectory { dir in
        let inputDir = dir.appendingPathComponent("cases", isDirectory: true)
        try FileManager.default.createDirectory(at: inputDir, withIntermediateDirectories: true)
        let file = inputDir.appendingPathComponent("suite.json")
        let data = Data("[]".utf8)
        try data.write(to: file)
        let load = { (input: Data) throws -> VerificationSuite in
            if input == data { return suite }
            return try VerificationSuite.record(from: input)
        }
        var calls: [String] = []
        let execute: Evaluate<JSON> = { op, input in
            calls.append(op)
            return Observation(output: input == .integer(0) ? .null : input, issue: nil)
        }
        let shared = dir.appendingPathComponent("shared")
        try FileManager.default.createSymbolicLink(at: shared, withDestinationURL: inputDir)
        let linkedFile = dir.appendingPathComponent("linked-suite.json")
        try FileManager.default.createSymbolicLink(at: linkedFile, withDestinationURL: file)
        let options = try Options(["--only", base.id, "--cases", shared.path, "--cases", linkedFile.path, "--examples", "1", "--seed", "42"])
        #expect(try run(options, directory: dir, binary: dir, registry: registry, caseDirectories: [inputDir], execute: execute, loadSuite: load) == 1)
        #expect(calls == [child.id, base.id, child.id])
        let report = try String(contentsOf: dir.appendingPathComponent("results/summary.md"), encoding: .utf8)
        #expect(report.contains("suite.json · zero follows zero"))
        #expect(!report.contains("same input"))
        let replay = try Options(["--replay", inputDir.path, "--only", child.id, "--cases", "not-used"])
        calls.removeAll()
        #expect(try run(replay, directory: dir, binary: dir, registry: registry, execute: execute, loadSuite: load) == 1)
        #expect(calls == [child.id])
        let list = try Options(["--list", "--cases", file.path, "--only", child.id])
        #expect(try run(list, directory: dir, binary: dir, registry: registry, loadSuite: load) == 0)
        #expect(throws: Usage.self) { try registry.select(["number/ec"]) }
        let duplicate = try Options(["--list", "--cases", file.path])
        #expect(throws: Usage.self) {
            try run(duplicate, directory: dir, binary: dir, registry: registry, loadSuite: { _ in VerificationSuite(scenarios: [base]) })
        }
        #expect(throws: Usage.self) {
            try run(replay, directory: dir, binary: dir, registry: registry, loadSuite: { _ in VerificationSuite(scenarios: [child]) })
        }
    }
}

@Test func savedAndEmbeddedExamplesReplayWithAndWithoutTheirDeclaringScenario() throws {
    let base = scenario("number/echo")
    let child = scenario("number/echo/small", replayFallback: base.id)
    let installed = try ScenarioRegistry([base])
    try withTemporaryDirectory { dir in
        let file = dir.appendingPathComponent("suite.json")
        try Data("[]".utf8).write(to: file)
        let options = try Options(["--only", child.id, "--cases", file.path, "--examples", "1", "--seed", "42"])
        let result = try run(
            options,
            directory: dir,
            binary: dir,
            registry: installed,
            execute: { _, _ in Observation(output: .integer(0), issue: nil) },
            loadSuite: { _ in VerificationSuite(scenarios: [child]) }
        )
        #expect(result == 1)
        let corpus = dir.appendingPathComponent("results", isDirectory: true)
        let saved = try #require(FileManager.default.contentsOfDirectory(at: corpus, includingPropertiesForKeys: nil).first { $0.pathExtension == "json" })
        let markdown = try String(contentsOf: corpus.appendingPathComponent("summary.md"), encoding: .utf8)
        let embeddedLine = try #require(markdown.split(separator: "\n").first { $0.hasPrefix("{") })
        let embedded = dir.appendingPathComponent("example.json")
        try Data(embeddedLine.utf8).write(to: embedded)
        for file in [saved, embedded] {
            let document = try VerificationSuite.record(from: Data(contentsOf: file))
            let record = try #require(document.cases.first?.record)
            #expect(record.operation == child.id && record.replayFallback == base.id && record.input == .integer(2))
            let replay = try Options(["--replay", file.path, "--only", child.id])
            for (registry, expected) in [(installed, base.id), (try ScenarioRegistry([base, child]), child.id)] {
                var calls: [String] = []
                let result = try run(replay, directory: dir, binary: dir, registry: registry) { op, input in
                    calls.append(op)
                    return Observation(output: input, issue: nil)
                }
                #expect(result == 0 && calls == [expected])
            }
        }
        let legacy = Record(operation: child.id, input: .integer(2))
        let legacyData = try encoded(legacy)
        #expect(!String(decoding: legacyData, as: UTF8.self).contains("replayFallback"))
        try legacyData.write(to: file)
        #expect(throws: Usage.self) {
            try run(Options(["--replay", file.path]), directory: dir, binary: dir, registry: installed)
        }
    }
}
