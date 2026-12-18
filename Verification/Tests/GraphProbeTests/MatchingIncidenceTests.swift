import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

@Test(arguments: ["blossom", "hopcroftKarp", "hungarianMinimizing", "hungarianMaximizing"])
func matchingGraphKeepsTheSelectedParallelEdgeAndIsolate(_ strategy: String) throws {
    let registry = try ScenarioRegistry(graphScenarios())
    let scenario = try #require(registry["matching/" + strategy])
    let graph = Input(
        count: 5,
        edges: [
            Arc(source: 0, target: 1, weight: -5, capacity: 1),
            Arc(source: 0, target: 1, weight: 6, capacity: 1),
            Arc(source: 2, target: 3, weight: 1, capacity: 1),
        ],
        order: [0, 1, 2, 3, 4],
        source: nil,
        target: nil,
        parameter: 0
    )
    let input = try JSON(encoding: graph)
    let worker = try graphWorkers().operation(scenario.workerOperation)
    let data = try worker.response(encoded(input))
    let output = try JSONDecoder().decode(JSON.self, from: data)
    #expect(try scenario.violation(input, output) == nil)
    guard case .object(let fields) = output else {
        Issue.record("Expected a matching")
        return
    }

    // Leave the optimal edge list and reciprocal partners intact.
    func corrupt(_ field: String, _ replacement: some Encodable, _ rule: String) throws {
        var changed = fields
        changed[field] = json(replacement)
        let failure = try scenario.violation(input, .object(changed))
        #expect(failure?.rule == rule)
    }

    let empty: [[Int]] = [[], [], [], [], []]
    try corrupt("vertices", [0, 1, 2, 3], "wrong matching vertices")
    try corrupt("members", [2], "wrong matching edge list")
    try corrupt("outgoing", empty, "wrong outgoing matching incidences")
    try corrupt("incoming", empty, "wrong incoming matching incidences")
    try corrupt("lookup", empty, "wrong matching edge lookup")
    try corrupt("acceptedAlternatives", [0], "accepted unselected parallel edge")
}
