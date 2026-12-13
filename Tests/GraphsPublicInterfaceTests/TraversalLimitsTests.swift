import Graphs
import Testing

@Test func combinesExclusionsAndHopLimits() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 3), (3, 4)])
    let visits = graph.search(from: 0, using: .bfs().excluding([1]).withinHops(1))
    #expect(visits.map(\.currentVertex) == [0, 2])
    let search = graph.search(from: 0, using: .dfs().excluding([1, 3]))
    #expect(Set(search.map(\.currentVertex)) == [0, 2])
    #expect(graph.unweightedDistances(from: 0, using: .bfs().withinHops(0)) == [0: 0])
}

@Test func reusablePoliciesPreserveOrderAndSource() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 1), (2, 3)])
    let rules = TraversalPolicy<Int>.excluding([0, 3]).allowing { from, to in from != 0 || to != 1 }
    let bfs = graph.search(from: 0, using: .bfs().applying(rules))
    #expect(bfs.map(\.currentVertex) == [0, 2, 1])
    let dfs = graph.search(from: 0, using: .dfs(order: .preorder).applying(rules).withinDepth(1))
    #expect(Array(dfs) == [0, 2])
    let postorder = graph.search(from: 0, using: .dfs().withinDepth(1).applying(rules))
    #expect(postorder.map(\.currentVertex) == [2, 0])
    #expect(graph.traverse(from: 0, using: .dfs().applying(rules).withinDepth(1)).vertices == [0, 2])
    #expect(graph.traverse(from: 0, using: .bfs().applying(rules).withinHops(1)).vertices == [0, 2])
    let iterative = graph.search(from: 0, using: .iterativelyDeepeningDFS(maxDepth: 2).applying(rules))
    #expect(Set(iterative.map(\.currentVertex)) == [0, 1, 2])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func weightedPoliciesRejectBeforeReadingCostsAndKeepAlternativeRoutes() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 1), (2, 3)])
        let rules = TraversalPolicy<Int>.excluding([3]).allowing { from, to in from != 0 || to != 1 }
        var reads: [Int] = []
        let weight = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.edge { edge in
            reads.append(edge.destination)
            return 1
        }
        let dijkstra = graph.search(from: 0, using: .dijkstra(weight: weight).applying(rules))
        let uniform = graph.search(from: 0, using: .uniformCostSearch(weight: weight).applying(rules))
        let informed = graph.search(from: 0, using: .aStar(weight: weight, heuristic: .uniform(0)).applying(rules))
        #expect(dijkstra.map(\.currentVertex) == [0, 2, 1])
        #expect(uniform.map(\.currentVertex) == [0, 2, 1])
        #expect(informed.map(\.currentVertex) == [0, 2, 1])
        #expect(reads == [2, 1, 2, 1, 2, 1])
    }
#endif

@Test func policyVetoesShortCircuitAndLeaveTheSourceEligible() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2)])
    var checked: [Int] = []
    let rules = TraversalPolicy<Int>.excluding([0, 1]).allowing { _, to in
        checked.append(to)
        return true
    }
    let visits = graph.search(from: 0, using: .dfs().applying(rules).allowingTraversal { _, to in to != 2 })
    #expect(visits.map(\.currentVertex) == [0])
    #expect(checked == [2])
    #expect(graph.traverse(from: 0, using: .depthLimitedDFS(maxDepth: 1).excluding([1])).vertices == [0, 2])
    #expect(Set(graph.traverse(from: 0, using: .iterativelyDeepeningDFS(maxDepth: 1).excluding([1])).vertices) == [0, 2])
}

@Test func endpointModifiersComposeInOrderAcrossSearches() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (2, 1), (2, 3)])
    let open: (Int, Int) -> Bool = { from, to in from != 0 || to != 1 }
    var checked: [Int] = []
    let bfs = graph.search(
        from: 0,
        using: .bfs().excluding([0, 3]).allowing(open).disallowing { _, to in
            checked.append(to)
            return false
        }.withinHops(2)
    )
    #expect(bfs.map(\.currentVertex) == [0, 2, 1])
    #expect(checked == [2, 1])
    let dfs = graph.traverse(from: 0, using: .dfs().allowing(open).disallowing { _, to in to == 3 })
    #expect(dfs.vertices == [0, 2, 1])
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        var reads: [Int] = []
        let cost = CostDefinition<InlineGraph<Int, SimpleEdge<Int>>, UInt>.edge { edge in
            reads.append(edge.destination)
            return 1
        }
        let search = graph.search(from: 0, using: .dijkstra(weight: cost).allowing(open).disallowing { _, to in to == 3 }.withinCost(2))
        #expect(search.map(\.currentVertex) == [0, 2, 1])
        #expect(reads == [2, 1])
    #endif
}
