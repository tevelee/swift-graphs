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
