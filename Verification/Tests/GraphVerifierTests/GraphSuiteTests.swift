import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import VerificationEngine

struct GraphSuiteTests {
    private func load(_ text: String) throws -> VerificationSuite {
        try GraphSuite.load(from: Data(text.utf8), registry: ScenarioRegistry(graphScenarios()))
    }

    @Test func oneDeclarationExercisesEachNamedAlgorithm() throws {
        let suite = try load(
            """
            {
              "algorithms": ["path/dijkstra", "path/bidirectional"],
              "cases": [{"name": "same endpoint", "graph": {"vertices": ["home"], "from": "home", "to": "home"}}],
              "generators": [{"id": "free-cycles", "generate": {"topology": "cycle", "weights": 0}}]
            }
            """
        )
        #expect(suite.cases.map(\.name) == ["same endpoint", "same endpoint"])
        #expect(suite.cases.map(\.record.operation) == ["path/dijkstra", "path/bidirectional"])
        #expect(suite.cases[0].record.input == suite.cases[1].record.input)
        for scenario in suite.scenarios {
            #expect(scenario.id == scenario.workerOperation + "/free-cycles")
            #expect(scenario.replayFallback == scenario.workerOperation)
            var rng = Generator(state: 42)
            let input = try scenario.generate(&rng).decode(Input.self)
            #expect(input.edges.count == input.count && input.edges.allSatisfy { $0.weight == 0 })
        }
        #expect(suite.scenarios.map(\.workerOperation) == suite.cases.map(\.record.operation))
    }

    @Test func aRecipeUsesTheInstalledPluginsWorkerAndCorrectnessCheck() throws {
        let custom = GraphOperation(family: "plugin", strategy: "vertexCount", lane: .analysis)
        let installed = VerificationScenario(
            custom.id,
            input: Input.self,
            workerOperation: "fixture/count",
            generate: { $0.graph(custom.profile) },
            check: { sample, output in try require(output == .integer(sample.count), "vertex count", sample.count, output) }
        )
        let data = Data(#"{"algorithms":["plugin/vertexCount"],"generators":[{"id":"three","generate":{"vertices":3}}]}"#.utf8)
        let suite = try GraphSuite.load(from: data, catalog: [custom], registry: ScenarioRegistry([installed]))
        let variant = try #require(suite.scenarios.first)
        #expect(variant.workerOperation == "fixture/count" && variant.replayFallback == custom.id)
        var rng = Generator(state: 0)
        let input = try variant.generate(&rng)
        #expect(try variant.violation(input, .integer(3)) == nil)
        #expect(try variant.violation(input, .integer(2))?.rule == "vertex count")
    }

    @Test func keepsHistoricalReplayEvidence() throws {
        let suite = try load(
            #"{"version":1,"operation":"path/dijkstra","input":{},"seed":42,"failure":"unreachable","output":null}"#
        )
        let record = try #require(suite.cases.first?.record)
        #expect(suite.scenarios.isEmpty && record.operation == "path/dijkstra")
        #expect(record.seed == 42 && record.failure == "unreachable" && record.output == .null)
    }

    @Test(arguments: [
        (#"{"algorithms":["path/typo"],"cases":[{"name":"a","graph":{"vertices":[]}}]}"#, "unknown graph algorithm 'path/typo'"),
        (#"{"algorithms":["traversal/bfs","traversal/bfs"],"generators":[{"id":"a","generate":{}}]}"#, "list each algorithm once"),
        (#"{"algorithms":["traversal/bfs"],"cases":[]}"#, "at least one case or generator"),
        (#"{"algorithms":["traversal/bfs"],"generators":[{"id":"bad/id","generate":{}}]}"#, "generator ID 'bad/id'"),
        (#"{"algorithms":["traversal/bfs"],"generators":[{"id":"a","generate":{}},{"id":"a","generate":{}}]}"#, "generator IDs must be unique"),
        (#"{"algorithms":["traversal/bfs"],"cases":[{"name":"orphan","graph":{"vertices":[],"from":"missing"}}]}"#, "case 'orphan' for traversal/bfs"),
        (#"{"algorithms":["path/dijkstra"],"generators":[{"id":"bad-weights","generate":{"weights":-1}}]}"#, "generator 'bad-weights' for path/dijkstra"),
        (#"{"algorithms":["path/dijkstra"],"cases":[{"name":"typo","graph":{"vertices":[],"edegs":[]}}]}"#, "cases[0].graph.edegs"),
        (#"{"algorithms":["path/dijkstra"],"generators":[{"id":"typo","generate":{"vertexes":2}}]}"#, "generators[0].generate.vertexes"),
    ])
    func identifiesInvalidDeclaration(_ document: String, _ diagnostic: String) {
        do {
            _ = try load(document)
            Issue.record("Accepted an invalid suite")
        } catch {
            #expect(String(describing: error).contains(diagnostic))
        }
    }
}
