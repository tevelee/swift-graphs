import Foundation
import Testing
import VerificationEngine
import VerificationModel

@testable import GraphVerification

private let branch = Input(
    count: 4,
    edges: [(0, 1, 5), (0, 2, 1), (2, 1, 1), (1, 3, 2)].map { Arc(source: $0.0, target: $0.1, weight: $0.2, capacity: 1) },
    order: [0, 1, 2, 3],
    source: 0,
    target: 3,
    parameter: 2
)

@Test func dfsChecksFinishOrderEvenWhenEveryVertexIsPresent() {
    #expect(violation("search/dfs", branch, json([3, 1, 2, 0])) == nil)
    #expect(violation("search/dfs", branch, json([3, 2, 1, 0])) != nil)
}

@Test func eagerTraversalChecksNontreeEdgesAndParallelEdges() {
    var g = branch
    g.edges.append(g.edges[0])
    let output = ["vertices": [0, 1, 2, 3], "edges": [0, 1, 4, 3, 2]]
    #expect(violation("traversal/bfs", g, json(output)) == nil)
    #expect(violation("traversal/bfs", g, json(["vertices": output["vertices"]!, "edges": [0, 1, 4, 3]])) != nil)
}

@Test func searchAndPathfindingOperationsAreAvailableForDiscovery() {
    let required = [
        "path/astarConsistent", "path/astarAdmissible", "path/astarUntilAny", "path/dijkstraUntilAny",
        "search/dijkstra", "search/uniformCost", "search/astar", "search/bfsFiltered", "search/dfsFiltered",
        "search/dfsPreorder", "search/dfsPostorder", "search/iterativelyDeepening", "traversal/bfs", "traversal/dfsPreorder",
        "traversal/dfsPostorder", "traversal/bestFirst", "traversal/multiSourceDepthLimited", "distance/multiSourceHops", "distance/bfsFiltered",
    ]
    #expect(Set(required).isSubset(of: GraphOperation.all.map(\.id)))
}

@Test func gridRoutesRespectOneWayPassagesAndDestinationCosts() throws {
    let suites = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Suites")
    let data = try Data(contentsOf: suites.appendingPathComponent("weighted-grid.json"))
    let suite = try GraphSuite.load(from: data, registry: ScenarioRegistry(graphScenarios()))
    #expect(suite.cases.map(\.record.operation) == ["path/gridAStar", "path/gridDijkstra"])
    for example in suite.cases {
        let grid = try example.record.input.decode(Input.self)
        let op = example.record.operation
        let cheapest = json(Route(source: 0, destination: 3, vertices: [0, 2, 3], edges: [1, 3]))
        #expect(violation(op, grid, cheapest) == nil)
        #expect(violation(op, grid, json(Route(source: 0, destination: 3, vertices: [0, 1, 3], edges: [0, 2])))?.rule == "path costs differ")
    }
}

@Test func weightedSearchChecksPriorityAndEverySettledPath() {
    var g = branch
    g.edges = [(0, 1, 1), (0, 2, 3), (1, 3, 8), (2, 3, 8)].map { Arc(source: $0.0, target: $0.1, weight: $0.2, capacity: 1) }
    g.heuristic = [0, 8, 0, 0]
    func visit(_ cost: Double, _ vertices: [Int], _ edges: [Int]) -> DistanceAndPath {
        DistanceAndPath(distance: cost, path: Route(source: 0, destination: vertices.last!, vertices: vertices, edges: edges))
    }
    let root = visit(0, [0], [])
    let a = visit(1, [0, 1], [0])
    let b = visit(3, [0, 2], [1])
    let goal = visit(9, [0, 1, 3], [0, 2])
    let dijkstra = json([root, a, b, goal])
    let aStar = json([root, b, a, goal])
    #expect(violation("search/dijkstra", g, dijkstra) == nil)
    #expect(violation("search/astar", g, aStar) == nil)
    #expect(violation("search/astar", g, dijkstra)?.rule == "settled out of priority order")
    #expect(violation("search/uniformCost", g, aStar)?.rule == "settled out of priority order")
    #expect(violation("search/dijkstra", g, json([root, a, a, b, goal]))?.rule == "incorrect settled vertices")
    #expect(violation("search/dijkstra", g, json([root, a, b, visit(9, [0, 2, 3], [1, 3])]))?.rule == "path costs differ")
}

@Test func multiGoalAcceptsTiesAndChecksTheCheapestReachableGoal() {
    var g = branch
    g.goals = [1, 2, 3]
    g.edges[1].weight = 5
    let a = json(Route(source: 0, destination: 1, vertices: [0, 1], edges: [0]))
    let b = json(Route(source: 0, destination: 2, vertices: [0, 2], edges: [1]))
    let farther = json(Route(source: 0, destination: 3, vertices: [0, 1, 3], edges: [0, 3]))
    for operation in GraphOperation.all where operation.profile.query == .multiGoal {
        let op = operation.id
        #expect(violation(op, g, a) == nil && violation(op, g, b) == nil)
        #expect(violation(op, g, farther)?.rule == "did not reach a cheapest goal")
        #expect(violation(op, g, .null)?.rule == "wrong goal reachability")
    }
    g.goals = []
    #expect(violation("path/dijkstraUntilAny", g, .null) == nil)
}

@Test func multiSourceRestartsWithAFreshDepthLimitAndHandlesNoSources() {
    var g = branch
    g.sources = [0, 1, 1]
    g.parameter = 1
    #expect(violation("distance/multiSourceHops", g, json([0, 0, 1, 1])) == nil)
    #expect(violation("traversal/multiSourceDepthLimited", g, json([0, 1, 2, 3])) == nil)
    #expect(violation("traversal/multiSourceDepthLimited", g, json([0, 1, 2])) != nil)
    g.sources = []
    #expect(violation("distance/multiSourceHops", g, json([Int?](repeating: nil, count: 4))) == nil)
    #expect(violation("traversal/multiSourceDepthLimited", g, json([Int]())) == nil)
}

@Test func heuristicPreconditionsSurviveReplayAndReduction() throws {
    var g = branch
    g.heuristic = [0, 0, 3, 0]
    let admissible = try #require(GraphOperation.named("path/astarAdmissible"))
    let consistent = try #require(GraphOperation.named("path/astarConsistent"))
    let search = try #require(GraphOperation.named("search/astar"))
    try g.validate(for: admissible)
    #expect(throws: Usage.self) { try g.validate(for: search) }
    g.heuristic = [0, 0, 4, 0]
    #expect(throws: Usage.self) { try g.validate(for: admissible) }
    g.heuristic = [0, 0, 1, 0]
    let pathOutput = json(Route(source: 0, destination: 3, vertices: [0, 1, 3], edges: [0, 3]))
    let original = Observation(output: pathOutput, issue: violation("path/astarConsistent", g, pathOutput))
    var calls = 0
    _ = try reduce(consistent, g, original) { candidate in
        try candidate.validate(for: consistent)
        calls += 1
        return Observation(output: nil, issue: nil)
    }
    #expect(calls > 0)
}

@Test func eagerBFSReportsEdgesInExaminationOrder() {
    #expect(violation("traversal/bfs", branch, json(["vertices": [0, 1, 2, 3], "edges": [1, 0, 3, 2]]))?.rule == "incorrect BFS edge examination order")
}

@Test func subdivisionDetectsWrongHopCountAndSharedCostErrors() throws {
    func measures(_ hops: Int, _ cost: Double) -> PathMeasures {
        PathMeasures(hops: hops, reachesTarget: true, dijkstraCost: cost, aStarCost: cost, aStarRouteIsValid: true)
    }
    func check(_ before: PathMeasures, _ after: PathMeasures) -> VerificationEngine.Issue? {
        violation("relations/subdivide", branch, json(PathRelationResult(original: before, transformed: after)))
    }
    #expect(check(measures(2, 4), measures(4, 4)) == nil)
    let wrongHops = try #require(check(measures(2, 4), measures(2, 4)))
    #expect(wrongHops.rule.contains("COO") && wrongHops.pair == [0, 3])
    #expect(check(measures(2, 7), measures(4, 7))?.rule.contains("adjacency list") == true)
}
