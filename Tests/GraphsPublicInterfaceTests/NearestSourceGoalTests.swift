import Graphs
import Testing

@Test func nearestSourceGoalStopsBeforeReadingItsSuccessors() {
    var expanded: [Int] = []
    let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
        expanded.append(vertex)
        return [[2], [2], [3], [4], []][vertex]
    }
    func check<G: IncidenceGraph, A: MultiSourceSearchAlgorithm>(_ graph: G, _ strategy: A)
    where A.Graph == G, G.VertexDescriptor == Int {
        expanded.removeAll()
        let distance = graph.shortestDistance(fromAnyOf: [0, 1], to: 3, using: strategy)
        #expect(distance != nil)
        #expect(!expanded.contains(3))

        expanded.removeAll()
        let path = graph.shortestPath(fromAnyOf: [0, 1], to: 3, using: strategy)
        #expect(path?.vertices.suffix(2) == [2, 3])
        #expect(!expanded.contains(3))

        expanded.removeAll()
        let root = graph.shortestPath(fromAnyOf: [3, 3], to: 3, using: strategy)
        #expect(root?.vertices == [3])
        #expect(expanded.isEmpty)
    }

    check(graph, .bfs())
    check(graph, .bfs().allowingTraversal { $0.to != 3 || $0.context.origin == 1 })
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        check(graph, .dijkstra(weight: .unit))
        check(graph, .uniformCostSearch(weight: .unit))
        check(graph, .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
        check(graph, .zeroOneBFS(weight: .uniform(1)))
    #endif
}

@Test func observedAndResumableNearestSearchesStillExpandTheDestination() {
    var expanded: [Int] = []
    let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
        expanded.append(vertex)
        return [[2], [2], [3], []][vertex]
    }
    var finished: [Int] = []
    let path = graph.shortestPath(
        fromAnyOf: [0, 1],
        to: 2,
        using: .bfs().observing { event in
            if case .vertexFinished(let vertex) = event { finished.append(vertex) }
        }
    )
    #expect(path?.vertices == [0, 2])
    #expect(finished == [0, 1, 2])
    #expect(expanded == finished)

    expanded.removeAll()
    let routes = graph.search(fromAnyOf: [0, 1], using: .bfs()).settledPaths()
    #expect(routes[2] == 1)
    #expect(expanded == [0, 1, 2])
    #expect(routes.path(to: 3)?.vertices == [0, 2, 3])
    #expect(expanded == [0, 1, 2, 3])
}

@Test func unusedSuccessorsCannotCancelTheNearestDistance() async throws {
    try await Task {
        let graph = try LazyIncidenceGraph { (vertex: Int) -> [Int] in
            if vertex == 2 { withUnsafeCurrentTask { $0?.cancel() } }
            return [2]
        }.withTaskCancellation { $0 }
        let cost = graph.shortestDistance(fromAnyOf: [0, 1], to: 2, using: .bfs())
        #expect(cost == 1)
        #expect(!Task.isCancelled)
    }.value
}

struct NearestSourcePredicateTests {
    @Test func eachQueryUsesOneFrontierAndSkipsTheMatchingRow() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            expanded.append(vertex)
            return [[2], [3], [4], [5], [], []][vertex]
        }
        let targets: Set<Int> = [3, 4]
        func check<G: IncidenceGraph, A: MultiSourceSearchAlgorithm>(_ graph: G, _ strategy: A)
        where A.Graph == G, G.VertexDescriptor == Int {
            expanded.removeAll()
            let sources = AnyIterator([0, 0, 1].makeIterator())
            let path = graph.shortestPath(fromAnyOf: sources, until: targets.contains, using: strategy)
            #expect(path?.vertices == [1, 3])
            #expect(!expanded.contains(3))
            #expect(Set(expanded).count == expanded.count)
            expanded.removeAll()
            let cost = graph.shortestDistance(fromAnyOf: [0, 1], until: targets.contains, using: strategy)
            #expect(cost != nil)
            #expect(!expanded.contains(3))
            #expect(Set(expanded).count == expanded.count)
        }
        check(graph, .bfs())
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            check(graph, .dijkstra(weight: .unit))
            check(graph, .uniformCostSearch(weight: .unit))
            check(graph, .dial(maximumEdgeWeight: 1, weight: .uniform(1)))
            check(graph, .zeroOneBFS(weight: .uniform(1)))
        #endif
    }

    @Test func aSharedJunctionIsTestedOnceAndTheWinningOriginSuppliesItsPath() {
        let graph = InlineGraph(edges: [(0, 2), (1, 2), (2, 3)])
        let strategy = graph.searchStrategy(.bfs()).allowingTraversal { $0.to != 3 || $0.context.origin == 1 }
        var tested: [Int] = []
        func matches(_ vertex: Int) -> Bool {
            tested.append(vertex)
            return vertex == 3
        }
        let path = graph.shortestPath(fromAnyOf: [0, 1], until: matches, using: strategy)
        #expect(path?.vertices == [1, 2, 3])
        #expect(tested == [0, 1, 2, 3])
        tested.removeAll()
        var finished: [Int] = []
        let observed = strategy.observing(.vertexFinished) { finished.append($0) }
        let result = graph.shortestPath(fromAnyOf: [0, 1], until: matches, using: observed)
        #expect(result?.vertices == [1, 2, 3])
        #expect(tested == [0, 1, 2, 3])
        #expect(finished == [0, 1, 2, 2, 3])
    }

    @Test func aNilVertexCanBeTheWinningDestination() {
        let graph = InlineGraph<Int?, SimpleEdge<Int?>>(edges: [(0, 1), (2, nil)])
        let path = graph.shortestPath(fromAnyOf: [0, 2], until: { $0 == nil }, using: .bfs().observing { _ in })
        #expect(path?.vertices == [2, nil])
        #expect(graph.shortestDistance(fromAnyOf: [0, 2], until: { $0 == nil }, using: .bfs()) == 1)
    }

    @Test func emptySourcesRootsMissingGoalsAndWorkLimits() {
        let graph = InlineGraph(edges: [(0, 2), (1, 3), (2, 4)])
        #expect(graph.shortestPath(fromAnyOf: [], until: { _ in true }) == nil)
        #expect(graph.shortestPath(fromAnyOf: [0, 1], until: { $0 == 1 })?.vertices == [1])
        #expect(graph.shortestDistance(fromAnyOf: [0, 1], until: { $0 == 5 }, using: .bfs()) == nil)
        let limited = graph.searchStrategy(.bfs()).stoppingAfterExpanding(2)
        #expect(graph.shortestPath(fromAnyOf: [0, 1], until: { $0 == 2 }, using: limited) == nil)
        #expect(graph.shortestDistance(fromAnyOf: [0, 1], until: { $0 == 2 }, using: limited) == nil)
    }

    @Test(arguments: [false, true])
    func cancellingThePredicateDiscardsTheMatch(observed: Bool) async throws {
        try await Task {
            let view = try InlineGraph(edges: [(0, 2), (1, 3)]).withTaskCancellation { $0 }
            var tested: [Int] = []
            func matches(_ vertex: Int) -> Bool {
                tested.append(vertex)
                withUnsafeCurrentTask { $0?.cancel() }
                return true
            }
            if observed {
                #expect(view.shortestPath(fromAnyOf: [0, 1], until: matches, using: .bfs().observing { _ in }) == nil)
            } else {
                #expect(view.shortestDistance(fromAnyOf: [0, 1], until: matches, using: .bfs()) == nil)
            }
            #expect(tested == [0])
        }.value
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedQueriesWaitForSettlementAndCanChangeOrigins() {
            let graph = WeightedGraph<Int, UInt>(edges: [(0, 2, 8), (0, 4, 5), (1, 3, 1), (3, 2, 1)])
            let goals: Set<Int> = [2, 4]
            let path = graph.shortestPath(fromAnyOf: [0, 1], until: goals.contains, weight: .value)
            #expect(path?.vertices == [1, 3, 2])
            #expect(graph.shortestDistance(fromAnyOf: [0, 1], until: goals.contains, weight: .value) == 2)
            #expect(graph.shortestPath(fromAnyOf: [0, 1], until: goals.contains)?.vertices == [0, 2])
        }
    #endif
}
