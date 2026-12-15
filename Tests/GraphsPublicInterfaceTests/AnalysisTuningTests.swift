#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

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
        let communities = graph.detectCommunities(using: .louvain().withResolution(1.5))
        #expect(communities == graph.detectCommunities(using: .louvain(resolution: 1.5)))
    }
#endif
