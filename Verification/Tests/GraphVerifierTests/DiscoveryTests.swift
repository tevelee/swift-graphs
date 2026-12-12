import Testing
import VerificationModel

@testable import GraphVerification
@testable import VerificationEngine

@Test func classificationsRecognizeInteractingShortestPathConditions() throws {
    let operation = try #require(GraphOperation.named("path/astarAdmissible"))
    var graph = Input(
        count: 3,
        edges: [
            Arc(source: 0, target: 2, weight: 5, capacity: 1),
            Arc(source: 0, target: 1, weight: 0, capacity: 1),
            Arc(source: 1, target: 2, weight: 3, capacity: 1),
            Arc(source: 1, target: 2, weight: 2, capacity: 1),
            Arc(source: 1, target: 2, weight: 2, capacity: 1),
        ],
        order: [0, 1, 2],
        source: 0,
        target: 2,
        parameter: 0
    )
    graph.heuristic = [2, 0, 0]
    try graph.validate(for: operation)
    #expect(
        operation.features(graph).isSuperset(of: [
            "cheaper detour", "tied minimum cost", "cheaper parallel edge later", "inconsistent heuristic", "zero weight",
        ])
    )
}

@Test func followUpsKeepValidQueriesAndRepeatAcrossRuns() throws {
    for id in [
        "path/astarAdmissible", "path/astarConsistent", "path/astarUntilAny", "traversal/multiSourceDepthLimited", "edits/list", "gridNeighborhood/lookup",
    ] {
        let scenario = try #require(graphScenarios().first { $0.id == id })
        func stream() throws -> [JSON] {
            var run = DiscoveryRun()
            var primary = Generator(state: 42)
            var extra = Generator(state: 72601)
            return try (0 ..< 20).map { _ in
                let sample = try run.select(scenario, candidates: 6, rng: &primary, extra: &extra)
                return try scenario.canonicalInput(sample)
            }
        }
        #expect(try stream() == stream())
    }
}
