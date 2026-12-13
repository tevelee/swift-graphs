import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func goalsUseFinalCostsAcrossAllMatchingVertices() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 2)
            (0, 2, 4)
            (2, 3, -6)
        }
        #expect(graph.shortestDistance(from: 0, until: { $0 == 1 || $0 == 3 }, using: .bellmanFord(weight: .value)) == -2)
        #expect(graph.shortestDistance(from: 0, to: 3, using: .spfa(weight: .value)) == -2)
        #expect(graph.shortestDistance(from: 3, to: 0, using: .bellmanFord(weight: .value)) == nil)
        let cycle = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (1, 0, -2)
        }
        #expect(cycle.shortestDistance(from: 0, to: 0, using: .spfa(weight: .value)) == nil)
        #expect(cycle.shortestDistance(from: 0, to: 1, using: .bellmanFord(weight: .value)) == nil)
    }
#endif
