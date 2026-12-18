#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    @Test func centralityIndexesParallelLinksLoopsAndEmptyRowsOnce() {
        var reads = Array(repeating: 0, count: 4)
        let graph = LazyIncidenceGraph { (vertex: Int) in
            reads[vertex] += 1
            return [[0, 1, 1, 2], [3], [], []][vertex]
        }.withVertices(0 ..< 4)
        let rank = graph.centrality(using: .pageRank(dampingFactor: 0.5, maxIterations: 1))
        // Each vertex gets 6/32 from restart and dangling mass. Vertex 0
        // sends two of its four shares to 1, and vertex 1 sends all to 3.
        #expect(rank.values.mapValues { $0 * 32 } == [0: 7, 1: 8, 2: 7, 3: 10])
        #expect(reads == [1, 1, 1, 1])

        let closeness = graph.centrality(using: .closeness())
        #expect(closeness.values == [0: 0.75, 1: 0, 2: 0, 3: 0])
        #expect(reads == [2, 2, 2, 2])
    }
#endif
