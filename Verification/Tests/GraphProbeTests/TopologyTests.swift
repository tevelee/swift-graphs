import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

struct TopologyTests {
    private func check(_ id: String, _ links: [(Int, Int)], _ mutations: [(String, JSON, String)]) throws {
        let graph = Input(
            count: 5,
            edges: links.map { Arc(source: $0.0, target: $0.1, weight: 1, capacity: 1) },
            order: [1, 3, 2, 4, 0],
            source: nil,
            target: nil,
            parameter: 0
        )
        let registry = try ScenarioRegistry(graphScenarios())
        let scenario = try #require(registry[id])
        let worker = try graphWorkers().operation(scenario.workerOperation)
        let input = try JSON(encoding: graph)
        let output = try JSONDecoder().decode(JSON.self, from: worker.response(encoded(input)))
        #expect(try scenario.violation(input, output) == nil)
        for (path, replacement, rule) in mutations {
            guard case .object(var fields) = output else {
                Issue.record("Expected an object for \(id)")
                return
            }
            let keys = path.split(separator: ".").map(String.init)
            if keys.count == 2 {
                guard case .object(var nested) = fields[keys[0]] else {
                    Issue.record("Missing \(path)")
                    continue
                }
                nested[keys[1]] = replacement
                fields[keys[0]] = .object(nested)
            } else {
                fields[path] = replacement
            }
            let violation = try scenario.violation(input, .object(fields))
            #expect(violation?.rule == rule, "\(id) accepted or misdiagnosed \(path)")
        }
    }

    private let dag = [(0, 2), (0, 1), (0, 2), (1, 3), (2, 3)]

    @Test(arguments: ["topology/dfs", "topology/kahn", "topology/priority"])
    func savedTopology(_ id: String) throws {
        try check(
            id,
            dag,
            [
                ("order", json([4, 0, 0, 1, 3]), "invalid topological permutation"),
                ("order", json([4, 2, 0, 1, 3]), "edge violates topological order"),
                ("witness", json([1]), "unexpected cycle witness"),
                ("storedBatches", json([[4, 0], [2, 1], [3]]), "wrong adjacency list generations"),
                ("rebuiltBatches", json([[0, 4], [1], [2], [3]]), "wrong reconstructed generations"),
                ("schedule.batches", json([[4, 0], [1, 2], [3]]), "wrong earliest generations"),
                ("schedule.saved", json([[4, 0], [2], [1], [3]]), "wrong saved generations"),
                ("reads.listings", json(2), "repeated vertex listing"),
                ("reads.rows", json([0, 1, 1, 2, 3]), "incorrect outgoing row coverage"),
                ("reads.edges", json([0, 1, 2, 3, 3]), "incorrect destination coverage"),
            ]
        )
    }

    @Test(arguments: ["topology/dfs", "topology/kahn", "topology/priority"])
    func blockingTopology(_ id: String) throws {
        try check(
            id,
            [(0, 1), (1, 2), (2, 1), (2, 3)],
            [
                ("witness", json([1, 2, 1]), "invalid cycle witness"),
                ("schedule.witness", json([1, 2, 3]), "invalid cycle witness"),
                ("schedule.blocking", json([3]), "wrong saved cycle"),
                ("storedBatches", json([[0, 4]]), "wrong adjacency list generations"),
                ("rebuiltBatches", json([[0, 4]]), "wrong reconstructed generations"),
                ("schedule.batches", json([[4, 0]]), "wrong earliest generations"),
                ("schedule.cyclic", json(false), "incorrect single-pass cycle decision"),
            ]
        )
    }

    @Test func queueTopology() throws {
        // Vertex 2 must overtake the waiting odd vertices once 0 finishes.
        try check("topology/priority", [(0, 2)], [("schedule.order", json([4, 0, 1, 3, 2]), "wrong ready order")])
        try check("topology/dfs", dag, [("schedule.order", json([4, 0, 2, 3, 1]), "edge violates topological order")])
        try check(
            "topology/kahn",
            dag,
            [
                ("schedule.order", json([4, 0, 2, 1, 3]), "wrong ready order"),
                ("order", json([4, 0, 1, 2, 3]), "wrong adjacency list ready order"),
                ("storedReady", json([[0, 4], [2, 1], [3]]), "wrong adjacency list ready generations"),
                ("stream", .null, "wrong lazy generations"),
                ("stream.batches", json([[4, 0]]), "wrong lazy generations"),
                ("stream.cycles", json([[3]]), "wrong lazy cycle count"),
            ]
        )
        try check(
            "topology/priority",
            dag,
            [
                ("order", json([0, 4, 1, 2, 3]), "wrong adjacency list ready order"),
                ("schedule.order", json([4, 0, 1, 2, 3]), "wrong ready order"),
                ("schedule.order", json([0, 4, 2, 1, 3]), "wrong ready order"),
            ]
        )
        try check(
            "topology/kahn",
            [(0, 2), (2, 2), (2, 3)],
            [
                ("storedReady", json([[0, 1, 4], [3]]), "wrong adjacency list ready generations"),
                ("stream.cycles", json([[3]]), "invalid cycle witness"),
                ("stream.batches", json([[4, 0, 1], [3]]), "wrong lazy generations"),
                ("schedule.order", json([4, 0, 1, 3]), "wrong ready order"),
            ]
        )
    }
}
