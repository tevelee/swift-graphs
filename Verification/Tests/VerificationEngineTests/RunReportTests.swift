import Foundation
import Testing

@testable import VerificationEngine

#if canImport(FoundationXML)
    import FoundationXML
#endif

@Test func reportsUseGitHubRevisionWhenGitCannotReadTheCheckout() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }

    let sha = "0123456789abcdef0123456789abcdef01234567"
    let report = Report(root: dir, registry: try ScenarioRegistry([]))
    try report.write(dir, seed: nil, rows: [], environment: ["GITHUB_SHA": sha])

    let summary = try String(contentsOf: dir.appendingPathComponent("summary.md"), encoding: .utf8)
    #expect(summary.contains("Library revision `\(sha)`"))
    struct Document: Decodable { let revision: String }
    let data = try Data(contentsOf: dir.appendingPathComponent("report/findings.json"))
    let document = try JSONDecoder().decode(Document.self, from: data)
    #expect(document.revision == sha)
}

@Test(arguments: [false, true])
func reportsCountAllInputsAndIdentifyCasesAcrossFormats(existingSummary: Bool) throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = dir.appendingPathComponent("cases.json")
    try Data().write(to: file)
    let name = "branches | <left> & \"right\""
    let scenario = VerificationScenario(
        "counts/identity",
        input: Int.self,
        generate: { _ in 3 },
        check: { sample, output in try require(.integer(sample) == output, "value < expected", sample, output) }
    )
    let suite = VerificationSuite(cases: [
        NamedCase(name: name, record: Record(operation: scenario.id, input: .integer(1))),
        NamedCase(name: "second", record: Record(operation: scenario.id, input: .integer(2))),
    ])
    let job = dir.appendingPathComponent("job.md")
    if existingSummary { try Data("Earlier step\n".utf8).write(to: job) }
    let status = try run(
        Options(["--cases", file.path, "--examples", "8", "--seed", "42", "--timeout-ms", "12"]),
        directory: dir,
        binary: dir,
        registry: ScenarioRegistry([scenario]),
        jobSummary: job,
        execute: { _, input in Observation(output: input == .integer(1) ? input : .integer(0), issue: nil) },
        loadSuite: { _ in suite }
    )
    #expect(status == 1)
    let report = dir.appendingPathComponent("results")
    let md = try String(contentsOf: report.appendingPathComponent("summary.md"), encoding: .utf8)
    #expect(md.contains("10 inputs · 1 passed · 9 failed") && md.contains("branches &#124; &lt;left&gt; &amp;"))
    #expect(md.contains("--timeout-ms 12 --replay -"))
    #expect(try String(contentsOf: job, encoding: .utf8) == (existingSummary ? "Earlier step\n" : "") + md)
    struct Counts: Decodable {
        struct Operation: Decodable {
            struct Result: Decodable { let name, outcome: String }
            let replays, generated, generatedFailures: Int
            let replayResults: [Result]
        }
        let operations: [Operation]
    }
    let counts = try JSONDecoder().decode(Counts.self, from: Data(contentsOf: report.appendingPathComponent("report/findings.json")))
    let op = try #require(counts.operations.first)
    #expect(op.replays == 2 && op.generated == 8 && op.generatedFailures == 8)
    #expect(op.replayResults.map(\.outcome) == ["passed", "failed"])
    #expect(op.replayResults.first?.name == "cases.json · " + name)
    let xml = try XMLDocument(contentsOf: report.appendingPathComponent("report/junit.xml"))
    let root = try #require(xml.rootElement())
    #expect(root.attribute(forName: "tests")?.stringValue == "3" && root.attribute(forName: "failures")?.stringValue == "2")
    let suiteNode = try #require(root.elements(forName: "testsuite").first)
    let tests = suiteNode.elements(forName: "testcase")
    #expect(tests.compactMap { $0.attribute(forName: "name")?.stringValue } == ["cases.json · " + name, "cases.json · second", "Generated inputs"])
    #expect(tests[0].elements(forName: "failure").isEmpty)
    #expect(tests[1].elements(forName: "failure").first?.stringValue?.contains("Expected: 2") == true)
    #expect(tests[2].elements(forName: "failure").first?.attribute(forName: "message")?.stringValue == "value < expected")
    #expect(tests[2].elements(forName: "system-out").first?.stringValue == "8 evaluated, 8 failed, seed 42")
}
