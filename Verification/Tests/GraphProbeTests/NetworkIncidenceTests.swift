import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

// The unique minimum forest takes the reciprocal edge 1 and edge 3.
// Parallel edges 0 and 2, the loop and the isolated vertex must stay distinguishable.
private let network = Input(
    count: 4,
    edges: [
        Arc(source: 0, target: 1, weight: 5, capacity: 1),
        Arc(source: 1, target: 0, weight: 1, capacity: 1),
        Arc(source: 0, target: 1, weight: 4, capacity: 1),
        Arc(source: 1, target: 2, weight: 2, capacity: 1),
        Arc(source: 2, target: 2, weight: 0, capacity: 1),
    ],
    order: [0, 1, 2, 3],
    source: nil,
    target: nil,
    parameter: 0
)

@Test(arguments: ["forest/prim", "forest/kruskal", "forest/boruvka"])
func forestContractsCheckTraversalOfTheSelectedLinks(_ id: String) throws {
    let registry = try ScenarioRegistry(graphScenarios())
    let scenario = try #require(registry[id])
    let input = try JSON(encoding: network)
    let worker = try graphWorkers().operation(scenario.workerOperation)
    let data = try worker.response(encoded(input))
    let output = try JSONDecoder().decode(JSON.self, from: data)
    #expect(try scenario.violation(input, output) == nil)
    guard case .object(let fields) = output else {
        Issue.record("Expected a forest")
        return
    }

    // Keep the vertex list, selected links and optimal weight unchanged.
    func corrupt(_ field: String, _ replacement: some Encodable, _ rule: String) throws {
        var changed = fields
        changed[field] = json(replacement)
        let failure = try scenario.violation(input, .object(changed))
        #expect(failure?.rule == rule)
    }

    try corrupt("members", [2, 6, 7], "wrong forest membership")
    try corrupt("outgoing", [[3], [2, 6], [7, 7], []], "wrong outgoing forest incidences")
    try corrupt("incoming", [[2], [3, 7], [6], [8]], "wrong incoming forest incidences")
    try corrupt("sources", [0, nil, 1, 0, nil, nil, 1, 2, nil, nil] as [Int?], "wrong forest sources")
    try corrupt("destinations", [nil, nil, 0, 1, nil, nil, 1, 2, nil, nil] as [Int?], "wrong forest destinations")
    let lookup: [[Int?]] = [[nil, 0, nil, nil], [2, nil, 6, nil], [nil, 7, nil, nil], [nil, nil, nil, nil]]
    try corrupt("lookup", lookup, "wrong forest edge lookup")
}

@Test(arguments: ["cut/stoerWagner", "articulation/tarjan"])
func cutAndBridgeContractsCheckTheReverseAndRejectedIncidences(_ id: String) throws {
    // Drop the isolate. The only bridge and the unique minimum cut both select link 3.
    var connected = network
    connected.count -= 1
    connected.order.removeLast()
    let scenario = try #require(try ScenarioRegistry(graphScenarios())[id])
    let input = try JSON(encoding: connected)
    let worker = try graphWorkers().operation(scenario.workerOperation)
    let output = try JSONDecoder().decode(JSON.self, from: worker.response(encoded(input)))
    #expect(try scenario.violation(input, output) == nil)
    guard case .object(var fields) = output else {
        Issue.record("Expected a cut or bridge result")
        return
    }

    let rule = id == "cut/stoerWagner" ? "wrong cut membership" : "wrong bridge membership"
    for members in [[6], [6, 7, 8, 9], [2, 3, 6, 7]] {
        fields["members"] = json(members)
        #expect(try scenario.violation(input, .object(fields))?.rule == rule)
    }
}
