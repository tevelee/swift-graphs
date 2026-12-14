import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func repeatedSourcesRetainPredecessors() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let strategy = DijkstraShortestPathAlgorithm<InlineGraph<Int, SimpleEdge<Int>>, UInt>(weight: .unit)
        var examined: [Int] = []
        let paths = graph.shortestPathsForAllPairs(using: strategy.allPairs().observing(.vertexExamined) { examined.append($0) })
        #expect(paths.path(from: 0, to: 2, in: graph)?.vertices == [0, 1, 2])
        #expect(paths.distance(from: 2, to: 0) == .infinite && examined.count == 6)
    }
#endif
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func discardsPartialRowsOnNegativeCycle() {
        let graph = InlineGraph(edges: [(1, 2), (3, 3)])
        let strategy = BellmanFordShortestPath<InlineGraph<Int, SimpleEdge<Int>>, Int>(weight: .uniform(-1))
        let paths = graph.shortestPathsForAllPairs(using: strategy.allPairs())
        #expect(paths.distances.isEmpty && paths.predecessors.isEmpty)
    }
#endif
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func infersDijkstraForRepeatedSources() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 3)
            (1, 2, 1)
        }
        let paths = graph.shortestPathsForAllPairs(using: .dijkstra(weight: .value).allPairs())
        #expect(paths.distance(from: 0, to: 2) == .finite(4))
        #expect(paths.distance(from: 2, to: 0) == .infinite)
    }
#endif
