import Foundation
import Testing

@testable import VerificationEngine

@Test func discoveryScoresNewPairsAndOnlyReportsSelectedCandidates() throws {
    let labels: [Set<String>] = [["a", "b"], ["b", "c"], ["a", "c"], ["a", "b", "c"]]
    var next = 0
    let scenario = VerificationScenario(
        "pair",
        input: Int.self,
        generate: { _ in
            defer { next += 1 }
            return [0, 1, 0, 2, 1, 2, 0, 3][next]
        },
        discovery: Discovery(classify: { labels[$0] }),
        check: { _, _ in }
    )
    var run = DiscoveryRun()
    var primary = Generator(state: 1)
    var extra = Generator(state: 2)
    func draw(_ count: Int) throws -> JSON {
        try run.select(scenario, candidates: count, rng: &primary, extra: &extra)
    }
    #expect(try draw(1) == .integer(0))
    #expect(try draw(1) == .integer(1))
    #expect(try draw(2) == .integer(2))
    #expect(try draw(2) == .integer(1))
    // Every pair is covered. The fourth combination should still win the tie.
    #expect(try draw(2) == .integer(3))
    #expect(run.pairCount == 3)
    #expect(run.hits == ["a": 3, "b": 4, "c": 4])
    #expect(run.examples.map(\.name) == ["a · b", "b · c", "a · c", "a · b · c"])
}

@Test func guidedGenerationKeepsRecipeConstraintsAndReplaysWitnessesByFeature() throws {
    let scenario = VerificationScenario(
        "number",
        input: Int.self,
        generate: { _ in 1 },
        discovery: Discovery(classify: { ["value \($0)"] }, mutate: { value, _ in value + 1 }),
        check: { _, _ in }
    )
    let fixed = scenario.varyingInputs(id: "number/fixed") { _ in 5 }
    let registry = try ScenarioRegistry([scenario, fixed])
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    var calls: [JSON] = []
    let execute: Evaluate<JSON> = { _, input in
        calls.append(input)
        return Observation(output: input, issue: nil)
    }
    let args = ["--examples", "2", "--seed", "42", "--candidates", "2"]
    #expect(try run(Options(args), directory: dir, binary: dir, registry: registry, execute: execute) == 0)
    #expect(calls == [.integer(1), .integer(2), .integer(5), .integer(5)])
    let report = "results/report/findings.json"
    calls = []
    let replay = try Options(["--replay", report, "--case", "value 2"])
    #expect(try run(replay, directory: dir, binary: dir, registry: registry, execute: execute) == 0)
    #expect(calls == [.integer(2)])
    for value in ["0", "17", "x"] {
        #expect(throws: Usage.self) { try Options(["--candidates", value]) }
    }
}

@Test func generateOnlyKeepsSuiteRecipesAndSkipsSavedInputs() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try Data().write(to: dir.appendingPathComponent("suite.json"))
    let scenario = VerificationScenario("count", input: Int.self, generate: { _ in 1 }, check: { _, _ in })
    let suite = VerificationSuite(
        cases: [NamedCase(name: "saved", record: Record(operation: "count", input: .integer(9)))],
        scenarios: [scenario.varyingInputs(id: "count/two") { _ in 2 }]
    )
    var seen: [JSON] = []
    let execute: Evaluate<JSON> = { _, input in
        seen.append(input)
        return Observation(output: input, issue: nil)
    }
    let options = try Options(["--cases", "suite.json", "--generate-only", "--examples", "1"])
    let registry = try ScenarioRegistry([scenario])
    #expect(try run(options, directory: dir, binary: dir, registry: registry, execute: execute, loadSuite: { _ in suite }) == 0)
    #expect(seen == [.integer(1), .integer(2)])
    #expect(throws: Usage.self) { try Options(["--generate-only", "--replay", "Corpus"]) }
}
