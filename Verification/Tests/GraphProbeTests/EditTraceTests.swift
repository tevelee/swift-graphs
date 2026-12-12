import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

@Test func deletingAShortcutThenReusingALabelChangesTheReachableVertices() throws {
    let edits: [Edit] = [
        .insert(vertex: 0), .insert(vertex: 1), .insert(vertex: 2),
        .connect(from: 0, to: 1), .connect(from: 1, to: 2), .connect(from: 0, to: 2),
        .disconnect(from: 0, to: 2), .remove(vertex: 1), .insert(vertex: 1),
    ]
    let registry = try ScenarioRegistry(graphScenarios())
    let workers = try graphWorkers()
    for backend in EditBackend.allCases {
        let scenario = try #require(registry[backend.id])
        let input = try scenario.canonicalInput(json(edits))
        let data = try workers.operation(backend.id).response(encoded(input))
        let states = try JSONDecoder().decode([EditSnapshot].self, from: data)
        #expect(try scenario.violation(input, json(states)) == nil)
        #expect(states.suffix(4).map { $0.vertices.last?.hops } == [1, 2, nil, nil])
        #expect(states.last?.vertexProperties == [1, 3, 9])
        #expect(states.last?.edgeProperties == [])
        #expect(throws: Usage.self) { try scenario.canonicalInput(json(edits + [.disconnect(from: 0, to: 1)])) }
    }
}

@Test func editReductionPreservesTheRuleAndKeepsDependenciesValid() throws {
    let registry = try ScenarioRegistry(graphScenarios())
    let scenario = try #require(registry[EditBackend.list.id])
    let edits: [Edit] = [
        .insert(vertex: 3), .insert(vertex: 1), .connect(from: 3, to: 1), .connect(from: 1, to: 1), .remove(vertex: 1), .remove(vertex: 3),
    ]
    func evaluate(_ id: String, _ input: JSON) throws -> Observation {
        let trace = try scenario.canonicalInput(input).decode([Edit].self)
        let rule = trace.contains(.connect(from: 1, to: 1)) && trace.contains(.remove(vertex: 1)) ? "loop" : "different"
        return Observation(output: input, issue: .init(rule: rule, expected: .bool(true), actual: .bool(false)))
    }
    let input = json(edits)
    let reduced = try scenario.reduce(input, evaluate(scenario.id, input), evaluate: evaluate)
    #expect(try reduced.input.decode([Edit].self) == [.insert(vertex: 1), .connect(from: 1, to: 1), .remove(vertex: 1)])
}
