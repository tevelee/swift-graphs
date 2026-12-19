import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

@Test func everyScenarioChecksItsRegisteredWorker() throws {
    let registry = try graphWorkers()
    for scenario in graphScenarios() {
        var generator = Generator(state: 72601 ^ fingerprint(scenario.id.utf8))
        let input = try scenario.generate(&generator)
        let worker = try registry.operation(scenario.workerOperation)
        let response = try worker.response(encoded(input))
        let output = try JSONDecoder().decode(JSON.self, from: response)
        #expect(try scenario.violation(input, output) == nil, "Scenario \(scenario.id) with input \(input.text)")
    }
}

@Test func explicitWorkerCanSupplyADifferentFixtureForACatalogOperation() throws {
    struct OutDegrees {
        var values: [Double]
        init(_ input: Input) {
            values = Array(repeating: 0, count: input.count)
            for arc in input.edges { values[arc.source] += 1 }
        }
    }

    var calls = 0
    let custom = WorkerOperation("centrality/degree", setup: OutDegrees.init) { degrees in
        calls += 1
        return degrees.values
    }
    let registry = try graphWorkers(custom: [custom])
    let arc = Arc(source: 1, target: 0, weight: 0, capacity: 1)
    let input = Input(count: 2, edges: [arc, arc], order: [0, 1], source: nil, target: nil, parameter: 0)
    let data = try JSONEncoder().encode(input)
    let response = try registry.operation(custom.id).response(data)
    #expect(try JSONDecoder().decode([Double].self, from: response) == [0, 2])
    #expect(calls == 1)
    #expect(throws: (any Error).self) { try graphWorkers(custom: [custom, custom]) }
}

@Test(arguments: ["distance/bellmanFordRows", "distance/spfaRows"])
func signedRowsShareSinglePassListings(id: String) throws {
    let worker = try graphWorkers().operation(id)
    let arcs = [Arc(source: 0, target: 1, weight: -2, capacity: 1), Arc(source: 1, target: 2, weight: 3, capacity: 1)]
    let input = Input(count: 3, edges: arcs, order: [2, 0, 1], source: nil, target: nil, parameter: 0)
    let data = try JSONEncoder().encode(input)
    let expected: [[Int?]] = [[0, -2, 1], [nil, 0, 3], [nil, nil, 0]]
    for _ in 0 ..< 2 {
        let response = try worker.response(data)
        #expect(try JSONDecoder().decode([[Int?]].self, from: response) == expected)
    }
}
