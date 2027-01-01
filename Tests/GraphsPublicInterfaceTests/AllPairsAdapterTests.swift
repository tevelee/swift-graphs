import Graphs
import Testing

@Test func allPairsDefaultsCountHopsEvenWhenEdgesHaveCosts() throws {
    let graph = WeightedGraph<Int, UInt> {
        (0, 1, 1)
        (1, 2, 1)
        (0, 2, 20)
    }
    let table: BoundAllPairsPaths<WeightedGraph<Int, UInt>, Int> = graph.shortestPathsForAllPairs()
    #expect(table.distance(from: 0, to: 2) == .finite(1))
    #expect(table.path(from: 0, to: 2)?.vertices == [0, 2])
    #expect(table.distance(from: 2, to: 0) == .infinite)
    #expect(table.distances == graph.shortestPathsForAllPairs(repeating: .bfs()).distances)
    let distances = Array(graph.lazy.shortestDistancesForAllPairs())
    #expect(distances == Array(graph.lazy.shortestDistancesForAllPairs(repeating: .bfs())))
    let sink = try #require(distances.first { $0.source == 2 })
    #expect(sink.isComplete && sink.distances == [2: 0])
    let paths: [BoundPaths<WeightedGraph<Int, UInt>, Int>] = Array(graph.lazy.shortestPathsForAllPairs())
    let first = try #require(paths.first { $0.source == 0 })
    #expect(first.path(to: 2)?.vertices == table.path(from: 0, to: 2)?.vertices)
    #expect(first.tree()?.depth(of: 2) == 1)
    #expect(paths.map(\.distances) == Array(graph.lazy.shortestPathsForAllPairs(repeating: .bfs()).map(\.distances)))
    for row in paths {
        let source = try #require(row.source)
        #expect(row.distances == table.distances[source])
    }
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        #expect(graph.shortestPathsForAllPairs(weight: .value).distance(from: 0, to: 2) == .finite(2))
    #endif
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func repeatedSourcesRetainPredecessors() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let strategy = Dijkstra<InlineGraph<Int, SimpleEdge<Int>>, UInt>(weight: .unit)
        var examined: [Int] = []
        let paths = graph.shortestPathsForAllPairs(using: strategy.allPairs().observing(.vertexExamined) { examined.append($0) })
        #expect(paths.path(from: 0, to: 2)?.vertices == [0, 1, 2])
        #expect(paths.distance(from: 2, to: 0) == .infinite && examined.count == 6)
    }
#endif
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func discardsPartialRowsOnNegativeCycle() {
        let graph = InlineGraph(edges: [(1, 2), (3, 3)])
        let strategy = BellmanFord<InlineGraph<Int, SimpleEdge<Int>>, Int>(weight: .uniform(-1))
        let paths = graph.shortestPathsForAllPairs(repeating: strategy)
        #expect(paths.distances.isEmpty && paths.predecessors.isEmpty)
    }
#endif
#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func infersDijkstraForRepeatedSources() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 3)
            (1, 2, 1)
        }
        let paths = graph.shortestPathsForAllPairs(repeating: .dijkstra(weight: .value))
        #expect(paths.distance(from: 0, to: 2) == .finite(4))
        #expect(paths.distance(from: 2, to: 0) == .infinite)
    }
#endif

@Test func rowsDeferSearchesAndStayIndependentOfTheTable() {
    var reads = 0
    let graph = InlineGraph(edges: [(0, 1), (1, 2)]).filterEdges { _ in
        reads += 1
        return true
    }
    let rows = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs())
    let paths = graph.lazy.shortestPathsForAllPairs(repeating: .bfs())
    #expect(reads == 0)
    let table = graph.shortestPathsForAllPairs(repeating: .bfs())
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
