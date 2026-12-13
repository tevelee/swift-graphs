import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func projectsOnlyFiniteDistances() {
        let graph = InlineGraph(edges: [(0, 1), (2, 3)])
        let strategy = DijkstraShortestPathAlgorithm<InlineGraph<Int, SimpleEdge<Int>>, UInt>(weight: .unit)
        let costs = graph.shortestDistances(from: 0, using: strategy.distancesOnly())
        #expect(costs == [0: 0, 1: 1])
    }
#endif
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func negativeCycleDoesNotWriteTentativeLabels() {
        let graph = InlineGraph(edges: [(1, 2), (2, 2)])
        let strategy = BellmanFordShortestPath<InlineGraph<Int, SimpleEdge<Int>>, Int>(weight: .uniform(-1))
        let rows = graph.shortestDistances(from: 1, using: strategy.distancesOnly())
        #expect(rows.isEmpty)
    }
#endif
