import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func bestFirstUsesOnlyTheHeuristicAndCollectsRelaxedEdges() {
        typealias G = InlineGraph<Int, SimpleEdge<Int>>
        let graph = G(edges: [(0, 1), (0, 2), (2, 1), (2, 0), (1, 3)])
        let estimate = Heuristic<G, UInt> { vertex, _ in vertex == 1 ? 10 : 0 }
        var events: [Int] = []
        let greedy = graph.traverse(
            from: 0,
            using: .bestFirst(heuristic: estimate).observing(.vertexExamined) { events.append($0) }
        )
        let search = AStarSearch<G, UInt, UInt, UInt>.aStar(weight: .uniform(0), heuristic: estimate, calculateTotalCost: { $1 })
        let relaxed = graph.traverse(from: 0, using: search.traversal(edges: .relaxed))
        #expect(greedy.vertices == [0, 2, 1, 3])
        #expect(greedy.vertices == events)
        #expect(greedy.edges.map(\.destination) == [1, 2, 3])
        #expect(relaxed.vertices == greedy.vertices)
        #expect(relaxed.edges == greedy.edges)
        let examined = graph.traverse(from: 0, using: search.traversal(edges: .examined))
        #expect(examined.edges.map(\.destination) == [1, 2, 1, 0, 3])
        let bounded = graph.traverse(from: 0, using: .aStar(weight: .unit, heuristic: estimate).excluding([1]).traversal(edges: .relaxed))
        #expect(bounded.vertices == [0, 2])
        #expect(bounded.edges.map(\.destination) == [2])
    }
#endif

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func weightedTraversalFactoriesInferTheGraphAndPreserveImprovements() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 5)
            (0, 2, 1)
            (2, 1, 1)
            (1, 0, 1)
        }
        let dijkstra = graph.traverse(from: 0, using: .dijkstra(weight: .value).traversal(edges: .relaxed))
        let uniform = graph.traverse(from: 0, using: .uniformCostSearch(weight: .value).traversal(edges: .relaxed))
        let informed = graph.traverse(
            from: 0,
            using: .aStar(weight: .value, heuristic: .uniform(UInt(0)), calculateTotalCost: +).traversal(edges: .relaxed)
        )
        #expect(dijkstra.vertices == [0, 2, 1])
        #expect(dijkstra.edges.map { graph[$0] } == [5, 1, 1])
        #expect(uniform.edges == dijkstra.edges)
        #expect(informed.edges == dijkstra.edges)
    }
#endif
