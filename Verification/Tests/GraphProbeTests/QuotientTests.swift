import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

// The cycle 0 → 2 → 1 → 0 crosses to 3 through three edges. Vertex 4 is isolated.
// Vertex 2 comes first in the supplied order, so its two links precede edge 4.
private let network = Input(
    count: 5,
    edges: [
        Arc(source: 0, target: 2, weight: 1, capacity: 1),
        Arc(source: 2, target: 1, weight: 1, capacity: 1),
        Arc(source: 1, target: 0, weight: 1, capacity: 1),
        Arc(source: 2, target: 3, weight: 1, capacity: 1),
        Arc(source: 1, target: 3, weight: 1, capacity: 1),
        Arc(source: 2, target: 3, weight: 1, capacity: 1),
        Arc(source: 3, target: 3, weight: 1, capacity: 1),
    ],
    order: [2, 1, 0, 3, 4],
    source: nil,
    target: nil,
    parameter: 2
)

@Test(arguments: ["condensation/default", "condensation/tarjan", "condensation/kosaraju", "quotient/partition"])
func quotientContractsDetectDamagedResults(_ id: String) throws {
    let registry = try ScenarioRegistry(graphScenarios())
    let scenario = try #require(registry[id])
    let input = try JSON(encoding: network)
    let worker = try graphWorkers().operation(scenario.workerOperation)
    let output = try JSONDecoder().decode(JSON.self, from: worker.response(encoded(input)))
    #expect(try scenario.violation(input, output) == nil)
    guard case .object(let fields) = output, case .object(let direct) = fields["direct"] else {
        Issue.record("Expected a quotient graph")
        return
    }

    func corrupt(_ property: String, _ replacement: JSON, _ rule: String, section: String = "direct") throws {
        var changed = fields
        guard case .object(var graph) = changed[section] else {
            Issue.record("Missing graph")
            return
        }
        graph[property] = replacement
        changed[section] = .object(graph)
        #expect(try scenario.violation(input, .object(changed))?.rule == rule)
    }

    try corrupt("keys", .array([]), "wrong quotient keys")
    try corrupt("members", .array([]), "wrong quotient members")
    try corrupt("links", .array([]), "wrong quotient crossing edges")
    try corrupt("links", .array([]), "wrong quotient crossing edges", section: "reduced")
    try corrupt("outgoing", .array([]), "wrong outgoing quotient rows")
    try corrupt("incoming", .array([]), "wrong incoming quotient rows")
    try corrupt("listings", .integer(2), "repeated quotient vertex scan")
    try corrupt("forward", json([0, 0]), "invalid quotient row reads")
    try corrupt("reverse", json([0, 0]), "invalid reverse quotient row reads")

    func corruptResult(_ property: String, _ replacement: JSON, _ rule: String) throws {
        var changed = fields
        changed[property] = replacement
        #expect(try scenario.violation(input, .object(changed))?.rule == rule)
    }

    try corruptResult("initializations", .integer(0), "wrong quotient initializations")
    try corruptResult("visits", .array([]), "wrong quotient reduction order")
    let singletons = json(network.order.indices.map { [$0] })
    if id.hasPrefix("condensation/") {
        try corruptResult("groups", singletons, "incorrect component partition")
        guard case .array(let links) = direct["links"], links.count == 1, case .object(var link) = links[0] else {
            Issue.record("Expected one crossing")
            return
        }
        #expect(link["edges"] == json([3, 5, 4]))
        for edges in [[3, 4, 5], [3, 3, 4], [3, 4], [3, 5, 4, 6]] {
            link["edges"] = json(edges)
            try corrupt("links", .array([.object(link)]), "wrong quotient crossing edges")
        }
    } else {
        try corruptResult("groups", singletons, "wrong caller partition")
        #expect(direct["members"] == json([[2, 4], [1], [0], []]))
        #expect(fields["visits"] == json([1, 2, 0]))
    }
}

@Test(arguments: ["condensation/default", "condensation/tarjan", "condensation/kosaraju", "quotient/partition"])
func singleGroupOnlyReadsRowsForDiscovery(_ id: String) throws {
    let registry = try ScenarioRegistry(graphScenarios())
    let scenario = try #require(registry[id])
    let graph = Input(count: 1, edges: [], order: [0], source: nil, target: nil, parameter: 0)
    let input = try JSON(encoding: graph)
    let worker = try graphWorkers().operation(scenario.workerOperation)
    let output = try JSONDecoder().decode(JSON.self, from: worker.response(encoded(input)))
    #expect(try scenario.violation(input, output) == nil)
    guard case .object(let fields) = output else {
        Issue.record("Missing quotient observations")
        return
    }
    for section in ["direct", "reduced"] {
        let discovery = section == "direct" && id != "quotient/partition"
        guard case .object(var snapshot) = fields[section] else {
            Issue.record("Missing quotient snapshot")
            return
        }
        var changed = fields
        snapshot["forward"] = discovery ? .array([]) : json([0])
        changed[section] = .object(snapshot)
        #expect(try scenario.violation(input, .object(changed))?.rule == "invalid quotient row reads")
        if !discovery {
            snapshot["forward"] = .array([])
            snapshot["listings"] = .integer(1)
            changed[section] = .object(snapshot)
            #expect(try scenario.violation(input, .object(changed))?.rule == "unnecessary quotient vertex scan")
        }
    }
}
