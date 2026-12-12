import Foundation
import Testing

@testable import VerificationEngine

/// Exercise the entire runner with two unrelated input schemas sharing a registry.
@Test func independentPluginsGenerateShrinkReportAndReplay() throws {
    struct Words: Codable { var values: [String] }
    let count = VerificationScenario(
        "text/repeated",
        input: Words.self,
        workerOperation: "text/count",
        generate: { rng in Words(values: Array(repeating: "same", count: rng.draw(2 ... 4))) },
        validate: { if $0.values.isEmpty { throw Usage("a word is required") } },
        check: { sample, output in
            try require(try output.decode(Int.self) == sample.values.count, "wrong word count", sample.values.count, output)
        },
        reduce: { sample, failure, evaluate in
            let candidate = Words(values: Array(sample.values.prefix(1)))
            let observation = try evaluate(candidate)
            if observation.issue != nil {
                return Reduction(input: candidate, observation: observation, probes: 1, status: "one word")
            }
            return Reduction(input: sample, observation: failure, probes: 1)
        },
        metrics: { ["words": $0.values.count] }
    )
    let identity = VerificationScenario(
        "numbers/identity",
        input: UInt64.self,
        generate: { _ in .max },
        check: { sample, output in
            try require(try output.decode(UInt64.self) == sample, "changed number", sample, output)
        }
    )

    let registry = try ScenarioRegistry([count, identity])
    #expect(try registry.select(["text"]) == [count.id])
    #expect(throws: Usage.self) { try registry.select(["unknown"]) }
    #expect(throws: Usage.self) { try ScenarioRegistry([count, count]) }

    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    var called: Set<String> = []
    let execute: Evaluate<JSON> = { workerID, input in
        called.insert(workerID)
        switch workerID {
            case "numbers/identity": return Observation(output: input, issue: nil)
            case "text/count": return Observation(output: .integer(0), issue: nil)
            default: throw Usage("unexpected worker \(workerID)")
        }
    }
    let options = try Options(["--seed", "42", "--examples", "2"])
    #expect(try run(options, directory: dir, binary: dir, registry: registry, execute: execute) == 1)
    #expect(called == ["text/count", "numbers/identity"])
    let corpus = dir.appendingPathComponent("results", isDirectory: true)
    let records = try FileManager.default.contentsOfDirectory(at: corpus, includingPropertiesForKeys: nil).filter { $0.pathExtension == "json" }
    #expect(records.count == 1)
    let saved = try #require(records.first)
    let record = try JSONDecoder().decode(Record.self, from: Data(contentsOf: saved))
    #expect(record.operation == count.id && record.output == .integer(0))
    #expect(try record.input.decode(Words.self).values == ["same"])
    let markdown = try String(contentsOf: corpus.appendingPathComponent("summary.md"), encoding: .utf8)
    #expect(markdown.contains("wrong word count") && markdown.contains("one word"))

    let replay = try Options(["--replay", saved.path])
    let status = try run(replay, directory: dir, binary: dir, registry: registry) { workerID, input in
        #expect(workerID == "text/count")
        return try Observation(output: .integer(input.decode(Words.self).values.count), issue: nil)
    }
    #expect(status == 0)
}

@Test func extraCaseFilesRunBeforeDiscoveryAndPreserveExplicitNull() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let scenario = VerificationScenario(
        "echo",
        input: String?.self,
        generate: { _ in "generated" },
        check: { sample, output in
            try require(json(sample) == output, "changed input", sample, output)
        }
    )
    let registry = try ScenarioRegistry([scenario])
    let file = dir.appendingPathComponent("empty.json")
    try encoded(Record(operation: "echo", input: .null, output: .null)).write(to: file)
    #expect(try JSONDecoder().decode(Record.self, from: Data(contentsOf: file)).output == .null)
    let options = try Options(["--cases", file.path, "--cases", file.path, "--examples", "1"])
    var inputs: [JSON] = []
    let status = try run(options, directory: dir, binary: dir, registry: registry) { _, input in
        inputs.append(input)
        return Observation(output: input, issue: nil)
    }
    #expect(status == 0 && inputs == [.null, .string("generated")])
}
