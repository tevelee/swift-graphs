#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    @Test func betweennessCountsEachUnorderedPairOnce() {
        let path = InlineGraph(edges: [(0, 1), (1, 0), (1, 2), (2, 1)])
        let raw = path.centrality(using: .betweenness(isDirected: false).unnormalized())
        #expect(raw.values == [0: 0, 1: 1, 2: 0])
        #expect(path.centrality(using: .betweenness(normalized: false, isDirected: false)).values == raw.values)
        let search = path.centrality(using: .betweenness(using: .bfs().recordingAllPredecessors(), isDirected: false).unnormalized())
        #expect(search.values == raw.values)
        #expect(path.centrality(using: .betweenness(isDirected: false)).values == path.centrality(using: .betweenness()).values)
    }

    @Test func betweennessPreservesTheExistingFactoryReference() {
        let make = BetweennessCentrality<InlineGraph<Int, SimpleEdge<Int>>>.betweenness
        let path = InlineGraph(edges: [(0, 1), (1, 0), (1, 2), (2, 1)])
        #expect(path.centrality(using: make(false)).values[1] == 2)
        #expect(path.centrality(using: .betweenness(isDirected: true).unnormalized()).values[1] == 2)
    }

    @Test func tuneScoresAndCommunityResolution() {
        var graph = AdjacencyList()
        let a = graph.addVertex()
        let b = graph.addVertex()
        let c = graph.addVertex()
        graph.addEdge(from: a, to: b)
        graph.addEdge(from: a, to: c)
        graph.addEdge(from: b, to: c)
        #expect(graph.centrality(using: .degree().unnormalized()).values[a] == 2)
        let between = graph.centrality(using: .betweenness().unnormalized())
        #expect(between.values == graph.centrality(using: .betweenness(normalized: false)).values)
        let eigen = graph.centrality(using: .eigenvector(maxIterations: 2).converging(to: 1e-10))
        #expect(eigen.values == graph.centrality(using: .eigenvector(maxIterations: 2, tolerance: 1e-10)).values)
        let communities = graph.communities(using: .louvain().withResolution(1.5))
        #expect(communities == graph.communities(using: .louvain(resolution: 1.5)))
    }
#endif
