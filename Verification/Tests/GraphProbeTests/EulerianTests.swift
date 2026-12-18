import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

@Test(arguments: ["euler/singlePass", "euler/undirected"])
func eulerianTrailsOnEveryThreeVertexDigraph(id: String) throws {
    try checkThreeVertexWalks(id)
}

@Test func eulerianChecksDistinguishParallelEdgesAndTheirIncidences() throws {
    let id = "euler/undirected"
    let scenario = try #require(try ScenarioRegistry(graphScenarios())[id])
    let worker = try graphWorkers().operation(id)
    let input = walkInput([(0, 1), (0, 1)])
    let output = try JSONDecoder().decode([String: JSON].self, from: worker.response(encoded(input)))
    try #require(try scenario.violation(json(input), .object(output)) == nil)
    func rule(_ key: String, _ value: JSON) throws -> String? {
        var changed = output
        changed[key] = value
        return try scenario.violation(json(input), .object(changed))?.rule
    }
    for key in ["path", "cycle"] {
        let valid = Route(source: 0, destination: 0, vertices: [0, 1, 0], edges: [0, 3])
        #expect(try rule(key, json(valid)) == nil)
        var wrong = valid
        wrong.edges = [0, 2]
        #expect(try rule(key, json(wrong)) == "trail must use each original edge once")
        wrong.edges = [0, 1]
        #expect(try rule(key, json(wrong)) == "edge does not join consecutive vertices")
        #expect(try rule(key, .null) == "incorrect Eulerian \(key) existence")
    }
    for key in ["hasPath", "hasCycle", "bfsPath", "bfsCycle", "dfsPath", "dfsCycle"] {
        #expect(try rule(key, .bool(false)) == "incorrect Eulerian \(key) decision")
    }
    #expect(try rule("rereads", json(["vertices"])) == "Eulerian query reopened a single-pass input")
}

@Test func filteredOrientationsPreserveEveryUndirectedEulerianTrail() throws {
    try checkThreeVertexWalks("euler/undirected", workerID: "euler/split")
}
