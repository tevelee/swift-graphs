import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

private func graph(_ pairs: [(Int, Int)], order: [Int] = [2, 1, 0]) -> Input {
    let edges = pairs.map { Arc(source: $0.0, target: $0.1, weight: 1, capacity: 1) }
    return Input(count: order.count, edges: edges, order: order, source: nil, target: nil, parameter: 0)
}

@Test(arguments: ["hamilton/singlePass", "hamilton/undirected"])
func hamiltonianWalksOnEveryThreeVertexDigraph(id: String) throws {
    try checkThreeVertexWalks(id)
}

@Test func hamiltonianChecksRejectIncorrectAnswersAndMisorientedEdges() throws {
    let id = "hamilton/undirected"
    let scenario = try #require(try ScenarioRegistry(graphScenarios())[id])
    let worker = try graphWorkers().operation(id)
    let input = walkInput([(0, 1), (1, 2)])
    let output = try JSONDecoder().decode([String: JSON].self, from: worker.response(encoded(input)))
    try #require(try scenario.violation(json(input), .object(output)) == nil)
    func rejected(_ key: String, _ value: JSON) throws -> Bool {
        var changed = output
        changed[key] = value
        guard let issue = try scenario.violation(json(input), .object(changed)) else { return false }
        return issue.rule != "invalid output shape"
    }
    #expect(try rejected("dirac", .bool(true)))
    #expect(try rejected("ore", .bool(true)))
    #expect(try rejected("hasPath", .bool(false)))
    #expect(try rejected("hasCycle", .bool(true)))
    #expect(try rejected("heuristicPath", .bool(false)))
    #expect(try rejected("heuristicCycle", .bool(true)))
    #expect(try rejected("rereads", json(["outgoing 1"])))
    for strategy in ["backtracking", "heuristic", "ordered"] {
        var walks = try #require(output[strategy]).decode([String: JSON].self)
        let valid = try #require(walks["between"]).decode(Route.self)
        #expect(valid.vertices == [2, 1, 0])
        walks["between"] = .null
        #expect(try rejected(strategy, .object(walks)))
        var wrong = valid
        wrong.edges = [1, 0]
        walks["between"] = json(wrong)
        #expect(try rejected(strategy, .object(walks)))
        walks["between"] = json(Route(source: 0, destination: 2, vertices: [0, 1, 2], edges: [0, 1]))
        #expect(try rejected(strategy, .object(walks)))
    }
}
