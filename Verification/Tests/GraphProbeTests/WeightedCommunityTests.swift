import Foundation
import GraphVerification
import Testing
import VerificationModel

@testable import GraphProbe
@testable import VerificationEngine

struct WeightedCommunityTests {
    @Test(arguments: ["sorted", "largestDegreeFirst"])
    func checksAWeightedDirectedPass(_ strategy: String) throws {
        let input = Input(
            count: 4,
            edges: [(2, 0, 1), (2, 0, 2), (0, 2, 1), (3, 1, 2), (1, 3, 2), (0, 1, 0)].map {
                Arc(source: $0.0, target: $0.1, weight: $0.2)
            },
            order: [1, 3, 0, 2],
            source: nil,
            target: nil,
            parameter: 2
        )
        let registry = try ScenarioRegistry(graphScenarios())
        let scenario = try #require(registry["weightedCommunities/" + strategy])
        let worker = try graphWorkers().operation(scenario.workerOperation)
        let request = try JSON(encoding: input)
        let output = try JSONDecoder().decode(JSON.self, from: worker.response(encoded(request)))
        #expect(try scenario.violation(request, output) == nil)

        let result = try output.decode(WeightedCommunities.self)
        #expect(result.groups == [[2, 0], [3, 1]])
        #expect(result.modularity == 0.5)

        try #require(result.events.count == 7)
        try #require(result.reads.count == 9)
        try #require(result.strengths.count == input.edges.count)
        try #require(result.visits.count == input.count)

        func reject(_ rule: String, _ change: (inout WeightedCommunities) -> Void) throws {
            var copy = result
            change(&copy)
            let issue = try scenario.violation(request, json(copy))
            #expect(issue?.rule == rule, "\(strategy) accepted or misdiagnosed \(rule)")
        }

        try reject("incorrect community input reads") { $0.reads[0] += 1 }
        try reject("incorrect community visit order") { $0.visits.reverse() }
        try reject("incorrect strength reads") { $0.strengths[0] = $0.strengths[1] }
        try reject("missing community phase") { $0.events[0] = .start(2) }
        try reject("missed improving community move") { $0.events.remove(at: 1) }
        try reject("non-improving or suboptimal community move") {
            $0.events[1] = .move(vertex: $0.visits[0], community: input.order[$0.visits[0]])
        }
        try reject("incorrect community iteration") { $0.events[3] = .finish(phase: 0, modularity: 0) }
        try reject("incorrect community improvement") { $0.events.remove(at: 4) }
        try reject("events after community convergence") { $0.events.append(.start(2)) }
        try reject("incorrect saved communities") { $0.groups.reverse() }
        try reject("incorrect directed modularity") { $0.modularity = 0 }

        for invalid in [-1, 65_536] {
            var malformed = input
            malformed.edges[0].weight = invalid
            #expect(throws: ProbeError.self) { try worker.response(encoded(json(malformed))) }
            #expect(throws: Usage.self) { try scenario.canonicalInput(json(malformed)) }
        }
    }

    @Test
    func rejectsAnImprovementWhenAnotherMoveIsBetter() throws {
        let input = Input(
            count: 3,
            edges: [Arc(source: 0, target: 1, weight: 1), Arc(source: 0, target: 2, weight: 2)],
            order: [0, 1, 2],
            source: nil,
            target: nil,
            parameter: 0
        )
        let registry = try ScenarioRegistry(graphScenarios())
        let scenario = try #require(registry["weightedCommunities/sorted"])
        let worker = try graphWorkers().operation(scenario.workerOperation)
        let request = try JSON(encoding: input)
        var result = try JSONDecoder().decode(WeightedCommunities.self, from: worker.response(encoded(request)))
        try #require(result.events.dropFirst().first == .move(vertex: 0, community: 2))
        result.events[1] = .move(vertex: 0, community: 1)
        let issue = try scenario.violation(request, json(result))
        #expect(issue?.rule == "non-improving or suboptimal community move")
    }
}
