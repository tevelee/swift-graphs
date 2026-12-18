import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

struct OrderedColoringTests {
    @Test(arguments: ["smallestLast", "reverseCuthillMcKee", "largestDegreeFirst", "sorted"])
    func verifiesEachPassAndOriginalIncidences(_ strategy: String) throws {
        let input = Input(
            count: 5,
            edges: [(0, 3), (0, 3), (3, 0), (3, 2), (2, 2), (2, 1)].map {
                Arc(source: $0.0, target: $0.1, weight: 1, capacity: 1)
            },
            order: [1, 3, 2, 4, 0],
            source: nil,
            target: nil,
            parameter: 0
        )
        let registry = try ScenarioRegistry(graphScenarios())
        let scenario = try #require(registry["orderedColoring/" + strategy])
        let worker = try graphWorkers().operation(scenario.workerOperation)
        let request = try JSON(encoding: input)
        let output = try JSONDecoder().decode(JSON.self, from: worker.response(encoded(request)))
        #expect(try scenario.violation(request, output) == nil)

        func reject(_ field: String, _ replacement: JSON, _ rule: String) throws {
            guard case .object(var fields) = output else {
                Issue.record("Missing ordering evidence")
                return
            }
            fields[field] = replacement
            let issue = try scenario.violation(request, .object(fields))
            #expect(issue?.rule == rule, "\(strategy) accepted or misdiagnosed \(field)")
        }
        try reject("order", json([1, 0, 2, 3, 4]), "incorrect standalone order")
        try reject("assigned", json([4, 3, 2, 1, 0]), "incorrect assignment order")
        try reject("examined", json([0, 0, 2, 3, 4, 5]), "incorrect incidence trace")
        try reject("colors", json([0, 0, 0, 0, 0]), "incorrect first-fit colors")
        try reject("proper", json(true), "incorrect ordered coloring status")
        try reject("count", json(0), "incorrect ordered color count")
        try reject("orderReads", json([0, 0, 0]), "incorrect ordering reads")
        try reject("colorReads", json([1, 5, 6]), "incorrect coloring reads")
    }
}
