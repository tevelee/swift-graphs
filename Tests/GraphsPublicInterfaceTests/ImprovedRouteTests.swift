import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func cheaperDetourReplacesTheSavedPredecessor() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 2, 5)
            (0, 1, 1)
            (1, 2, 2)
        }
        let row = graph.shortestPaths(from: 0, using: .dijkstra(weight: .value))
        #expect(row.distance(to: 2) == .finite(3))
        #expect(row.path(to: 2, in: graph)?.vertices == [0, 1, 2])
    }
#endif
