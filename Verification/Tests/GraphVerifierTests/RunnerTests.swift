import Foundation
import Testing
import VerificationModel

@testable import GraphVerification
@testable import VerificationEngine

private func emptyGraph(_ count: Int) -> Input {
    Input(count: count, edges: [], order: Array(0 ..< count), source: nil, target: nil, parameter: 0)
}

@Test func probeRecoversAfterTimeoutExitAndMalformedReply() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let script = dir.appendingPathComponent("worker")
    try """
    [ "$1" = "--stream" ] || exit 1
    while IFS= read -r line; do
      case "$line" in
        *'"count":3'*) exec /bin/sleep 10 ;;
        *'"count":4'*) echo 'intentional probe exit' >&2; exit 7 ;;
        *'"count":5'*) echo invalid ;;
        *) echo false ;;
      esac
    done
    """.write(to: script, atomically: true, encoding: .utf8)
    // Probe passes the operation as argv[1]. Let sh read the fixture as data so Linux
    // never has to exec a freshly written file while other tests are spawning workers.
    let probe = Probe(binary: URL(fileURLWithPath: "/bin/sh"), timeout: .milliseconds(500))
    for (count, symptom) in [(3, "timed out"), (4, "closed"), (5, "invalid JSON")] {
        let failure = try #require(try probe.evaluate(script.path, json(emptyGraph(count))).issue)
        #expect(failure.process && failure.actual.text.contains(symptom))
        if count == 4 { #expect(failure.witness["probe stderr (last 4 KiB)"]?.text.contains("intentional probe exit") == true) }
        let recovered = try probe.evaluate(script.path, json(emptyGraph(2)))
        #expect(recovered.issue == nil && recovered.output == .bool(false))
    }
}

@Test func reportEmbedsReplayAndRecomputesEvidence() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    let record = try JSONDecoder().decode(
        Record.self,
        from: Data(contentsOf: root.appendingPathComponent("Verification/Corpus/color-dsatur-33511812f7b15dd5.json"))
    )
    func observed(_ op: String, _ sample: JSON) throws -> Observation {
        let input = try sample.decode(Input.self)
        let result = json(Coloring(colors: Array(repeating: 0, count: input.count), count: input.vertices.isEmpty ? 0 : 1, proper: input.edges.isEmpty))
        return Observation(output: result, issue: violation(op, input, result))
    }
    // The launcher can see a symlink to the checkout while #filePath uses its physical path.
    let checkout = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createSymbolicLink(at: checkout, withDestinationURL: root)
    defer { try? FileManager.default.removeItem(at: checkout) }
    var report = Report(root: checkout, registry: try ScenarioRegistry(graphScenarios()), replayCommand: "Verification/run")
    for origin in ["saved", "generated"] {
        _ = try report.record(record.operation, record.input, observed(record.operation, record.input), origin: origin, seed: 42, evaluate: observed)
    }
    var row = Row(operation: record.operation)
    let issue = try observed(record.operation, record.input).issue
    row.recordReplay("saved", issue: issue)
    row.recordGenerated(issue: issue)
    try report.write(dir, seed: 42, rows: [row], environment: [:])
    let markdown = try String(contentsOf: dir.appendingPathComponent("summary.md"), encoding: .utf8)
    let replay = try #require(markdown.components(separatedBy: "Verification/run --replay - <<'JSON'\n").last?.components(separatedBy: "\nJSON\n").first)
    let embedded = try JSONDecoder().decode(Record.self, from: Data(replay.utf8))
    #expect(embedded.operation == record.operation)
    let input = try record.input.decode(Input.self)
    #expect(try embedded.input.decode(Input.self) == input)
    struct Details: Decodable { let findings: [Finding] }
    let data = try Data(contentsOf: dir.appendingPathComponent("report/findings.json"))
    let findings = try JSONDecoder().decode(Details.self, from: data).findings
    let finding = try #require(findings.first)
    #expect(findings.count == 1 && finding.origins.map(\.origin) == ["saved", "generated"])
    #expect(try finding.output == observed(record.operation, record.input).output && finding.expected != finding.actual)
    #expect(finding.witness["edge ID"] == .integer(0) && finding.probe != nil)
    let checker = try #require(finding.checker?.split(separator: ":").first)
    #expect(checker.hasPrefix("Verification/Sources/GraphVerification/"))
    #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent(String(checker)).path))
    #expect(finding.comparisons.count == 2)
    // Existing report readers access graph metrics directly on each origin.
    struct LegacyReport: Decodable {
        struct Item: Decodable {
            struct Size: Decodable { let vertices, edges: Int }
            let origins: [Size]
        }
        let findings: [Item]
    }
    let size = try #require(JSONDecoder().decode(LegacyReport.self, from: data).findings.first?.origins.first)
    #expect(size.vertices == input.count && size.edges == input.edges.count)
}

@Test func flowCheckerHandlesIntermediateCapacitiesBeyondInt() {
    var g = emptyGraph(3)
    g.source = 0
    g.target = 2
    g.edges = [
        Arc(source: 0, target: 1, weight: .min, capacity: .max),
        Arc(source: 0, target: 1, weight: .min, capacity: .max),
        Arc(source: 1, target: 2, weight: 0, capacity: 1),
    ]
    let output = json(Flow(value: 1, flows: [1, 0, 1], cost: nil, feasible: nil))
    #expect(violation("flow/dinic", g, output) == nil)
}

@Test(arguments: ["condensation/default", "condensation/tarjan", "condensation/kosaraju", "quotient/partition"])
func quotientReportsShowVertexOrderAndSource(_ id: String) throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    var input = emptyGraph(4)
    input.order = [1, 3, 0, 2]
    input.parameter = 2
    let operation = try #require(GraphOperation.named(id))
    let issue = VerificationEngine.Issue(rule: "wrong quotient crossing edges", expected: .array([]), actual: .array([]))
    let report = graphPresentation(operation, input, issue, root: root)
    #expect(report.details.contains { $0.contains("[2, 0, 3, 1]") })
    #expect(report.probe?.file == "Verification/Sources/GraphProbe/Quotients.swift")
    let saved = VerificationEngine.Issue(
        rule: issue.rule,
        expected: issue.expected,
        actual: issue.actual,
        context: ["projection": json("reduced")]
    )
    let reduced = graphPresentation(operation, input, saved, root: root)
    #expect(reduced.probe?.line != nil)
    #expect(report.probe?.line != reduced.probe?.line)
    if id == "quotient/partition" {
        #expect(report.details.contains { $0.contains("[[2], [0], [3], []]") })
    } else {
        #expect(report.comparisons.count == 2)
        #expect(report.comparisons.allSatisfy { $0.operation != id && $0.input == input })
    }
}
