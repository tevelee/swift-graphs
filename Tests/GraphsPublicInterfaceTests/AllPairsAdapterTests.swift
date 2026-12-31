import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func repeatedSourcesRetainPredecessors() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let strategy = Dijkstra<InlineGraph<Int, SimpleEdge<Int>>, UInt>(weight: .unit)
        var examined: [Int] = []
        let paths = graph.allPairs.shortestPaths(using: strategy.allPairs().observing(.vertexExamined) { examined.append($0) })
        #expect(paths.path(from: 0, to: 2, in: graph)?.vertices == [0, 1, 2])
        #expect(paths.distance(from: 2, to: 0) == .infinite && examined.count == 6)
    }
#endif
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func discardsPartialRowsOnNegativeCycle() {
        let graph = InlineGraph(edges: [(1, 2), (3, 3)])
        let strategy = BellmanFord<InlineGraph<Int, SimpleEdge<Int>>, Int>(weight: .uniform(-1))
        let paths = graph.allPairs.shortestPaths(repeating: strategy)
        #expect(paths.distances.isEmpty && paths.predecessors.isEmpty)
    }
#endif
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func infersDijkstraForRepeatedSources() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 3)
            (1, 2, 1)
        }
        let paths = graph.allPairs.shortestPaths(repeating: .dijkstra(weight: .value))
        #expect(paths.distance(from: 0, to: 2) == .finite(4))
        #expect(paths.distance(from: 2, to: 0) == .infinite)
    }
#endif

@Test func choosingAllPairsDefersWorkAndKeepsTableAndRowsIndependent() {
    var reads = 0
    let graph = InlineGraph(edges: [(0, 1), (1, 2)]).filterEdges { _ in
        reads += 1
        return true
    }
    let pairs = graph.allPairs
    let rows = pairs.distanceRows(using: .bfs())
    let paths = pairs.shortestPathRows(using: .bfs())
    #expect(reads == 0)
    let table = pairs.shortestPaths(repeating: .bfs())
    let tableReads = reads
    #expect(tableReads > 0)
    #expect(table.distance(from: 0, to: 2) == .finite(2))
    #expect(table.distance(from: 2, to: 0) == .infinite)
    #expect(Array(rows).map(\.source) == [0, 1, 2])
    let rowReads = reads
    #expect(rowReads > tableReads)
    #expect(Array(paths).compactMap(\.source) == [0, 1, 2])
    #expect(reads > rowReads)
}
