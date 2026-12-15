import Graphs
import Testing

@Test func minimumHopTiesNeedNoStrategy() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3), (2, 3), (1, 3)])
    let paths = graph.allShortestPaths(from: 0, to: 3)
    #expect(paths.count == 3)
    #expect(Set(paths.map(\.vertices)) == [[0, 1, 3], [0, 2, 3]])
    #expect(graph.allShortestPaths(from: 3, to: 0).isEmpty)
    #expect(graph.allShortestPaths(from: 1, to: 1).map(\.vertices) == [[1]])
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func weightedDistanceInfersStoredAndCheckedCosts() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 7)
            (0, 2, 2)
            (2, 1, 3)
        }
        #expect(graph.shortestDistance(from: 0, to: 1, weight: .value) == 5)
        #expect(graph.shortestDistance(from: 1, to: 0, weight: .value) == nil)
        let signed = WeightedGraph<Int, Double> { (0, 1, 2.5) }
        let cost: Double? = signed.shortestDistance(from: 0, to: 1, weight: .nonnegative(.value))
        #expect(cost == 2.5)
    }
#endif
