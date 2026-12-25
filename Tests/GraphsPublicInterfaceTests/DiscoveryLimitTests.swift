import Graphs
import Testing

@Test func discoveryLimitIsPerIteratorAndIncludesSource() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 3), (1, 4)])
    var found: [Int] = []
    let visits = graph.search(
        from: 0,
        using: .bfs().allowingTraversal { _, to in to != 1 }
            .stoppingAfterDiscovering(2).observing(.vertexDiscovered) { found.append($0) }
    )
    #expect(visits.map(\.currentVertex) == [0, 2])
    #expect(visits.map(\.currentVertex) == [0, 2])
    #expect(found == [0, 2, 0, 2])
    #expect(Array(graph.search(from: 0, using: .bfs().stoppingAfterDiscovering(0))).isEmpty)
}

@Test func exhaustedBudgetSkipsOutgoingRows() {
    var expansions: [Int] = []
    let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
        expansions.append(v)
        return [v + 1, v + 2]
    }
    let visits = graph.search(from: 0, using: .bfs().stoppingAfterDiscovering(2))
    #expect(visits.map(\.currentVertex) == [0, 1])
    #expect(expansions == [0])
}

@Test func expansionBudgetStopsBFSBeforeQueuedVerticesAreExamined() {
    var rows: [Int] = []
    let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
        rows.append(v)
        return [v + 1, v + 2]
    }
    let visits = graph.search(from: 0, using: .bfs().stoppingAfterExpanding(1).allowingTraversal { _, _ in true })
    #expect(visits.map(\.currentVertex) == [0])
    #expect(visits.map(\.currentVertex) == [0])
    #expect(rows == [0, 0])
    #expect(graph.shortestDistances(from: 0, using: .bfs().stoppingAfterDiscovering(2)) == [0: 0, 1: 1])
    #expect(graph.shortestDistance(from: 0, to: 1, using: .bfs().stoppingAfterExpanding(1)) == nil)
    #expect(graph.shortestPath(from: 0, to: 1, using: .bfs().stoppingAfterExpanding(1)) == nil)
}

@Test func boundedDFSFinishesTheActiveStackWithoutReadingMoreRows() {
    var rows: [Int] = []
    let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
        rows.append(v)
        return [v + 1, v + 2]
    }
    let visits = graph.search(from: 0, using: .dfs().stoppingAfterDiscovering(2).allowingTraversal { $0.to != 1 })
    #expect(visits.map(\.currentVertex) == [2, 0])
    #expect(visits.map(\.currentVertex) == [2, 0])
    #expect(rows == [0, 0])
    let ordered = graph.search(from: 0, using: .dfs(order: .preorder).stoppingAfterExpanding(3).stoppingAfterDiscovering(2))
    #expect(Array(ordered) == [0, 1])
    #expect(rows == [0, 0, 0])
    #expect(Array(graph.search(from: 0, using: .dfs().stoppingAfterExpanding(0))).isEmpty)
    #expect(Array(graph.search(from: 0, using: .dfs(order: .preorder).stoppingAfterDiscovering(0))).isEmpty)
    #expect(rows == [0, 0, 0])
}

@Test func eagerDFSResumesExaminedRowsAndKeepsEdgesBeyondTheDiscoveryLimit() {
    var opened: [Int] = []
    let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
        opened.append(vertex)
        switch vertex {
            case 0: return [1, 2, 3]
            case 1: return [0, 4]
            default: return []
        }
    }
    var examined: [SimpleEdge<Int>] = []
    let result = graph.traverse(
        from: 0,
        using: .dfs(order: .postorder).stoppingAfterDiscovering(4)
            .observing(.edgeExamined) { examined.append($0) }
    )

    // The entire root row is examined before descent. On return from 1,
    // discovering 2 spends the last visit, so neither 2 nor 3 opens a row.
    #expect(opened == [0, 1, 4])
    #expect(result.vertices == [4, 1, 2, 0])
    #expect(result.edges.map(\.source) == [0, 0, 0, 1, 1])
    #expect(result.edges.map(\.destination) == [1, 2, 3, 0, 4])
    #expect(examined == result.edges)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func weightedExpansionBudgetsCountOnlyActualExaminations() {
        var rows: [Int] = []
        let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
            rows.append(v)
            return [v + 1]
        }
        let dijkstra = graph.search(from: 0, using: .dijkstra(weight: .unit).stoppingAfterExpanding(2).stoppingAfterExpanding(3))
        #expect(dijkstra.map(\.currentVertex) == [0, 1])
        #expect(dijkstra.map(\.currentVertex) == [0, 1])
        let uniform = graph.search(from: 0, using: .uniformCostSearch(weight: .unit).stoppingAfterExpanding(1))
        #expect(uniform.map(\.currentVertex) == [0])
        let informed = graph.search(from: 0, using: .aStar(weight: .unit, heuristic: .uniform(0)).stoppingAfterExpanding(1))
        #expect(informed.map(\.currentVertex) == [0])
        #expect(rows == [0, 1, 0, 1, 0, 0])
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func aStarChargesReopenedVerticesToTheExpansionBudget() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 1), (1, 3)])
        let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.edge { edge in
            if edge.destination == 2 { return 0 }
            return edge.source == 2 ? 2 : 8
        }
        let visits = graph.search(
            from: 0,
            using: .aStar(weight: weight, heuristic: .init { vertex, _ in vertex == 2 ? UInt(10) : 0 }).stoppingAfterExpanding(4)
        )
        #expect(visits.map(\.currentVertex) == [0, 1, 2, 1])
    }
#endif

@Test func genericBudgetPreservesPoliciesAndSkipsZeroBudgetEvents() {
    func bounded<S: ExpansionLimitConfigurable>(_ strategy: S) -> S {
        strategy.stoppingAfterExpanding(0)
    }
    let graph = InlineGraph(edges: [(0, 1)])
    var found: [Int] = []
    let visits = graph.search(
        from: 0,
        using: bounded(BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>()).observing(.vertexDiscovered) { found.append($0) }
    )
    #expect(Array(visits).isEmpty)
    #expect(found.isEmpty)
}

@Test func boundedSelfDistanceRequiresASourceVisit() {
    var rows: [Int] = []
    let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
        rows.append(v)
        return [v + 1]
    }
    let bfs = BreadthFirstSearch<LazyIncidenceGraph<Int, SimpleEdge<Int>, LazyMapCollection<[Int], SimpleEdge<Int>>>>()
    for limited in [bfs.stoppingAfterDiscovering(0), bfs.stoppingAfterExpanding(0)] {
        var seen: [Int] = []
        let observed = limited.observing(.vertexExamined) { seen.append($0) }
        #expect(graph.shortestDistance(from: 0, to: 0, using: limited) == nil)
        #expect(graph.shortestDistance(from: 0, to: 0, using: observed) == nil)
        #expect(graph.shortestDistance(from: 0, to: 0, using: limited) == nil)
        #expect(graph.shortestPath(from: 0, to: 0, using: limited) == nil)
        #expect(graph.shortestDistances(from: 0, using: limited).isEmpty)
        #expect(graph.search(from: 0, using: limited).settledPaths()[0] == nil)
        #expect(seen.isEmpty && rows.isEmpty)
    }
    #expect(graph.shortestDistance(from: 0, to: 0, using: .bfs().stoppingAfterDiscovering(1)) == 0)
    #expect(graph.shortestDistance(from: 0, to: 0, using: .bfs()) == 0)
    #expect(rows.isEmpty)
    #expect(graph.shortestDistance(from: 0, to: 0, using: .bfs().withinHops(0)) == 0)
}
