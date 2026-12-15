#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    @Test func personalizationPreservesRankParameters() throws {
        let g = InlineGraph(edges: [(0, 1), (1, 2)])
        let weights = DictionaryPropertyMap([0: 1.0], defaultValue: 0.0)
        let base = PageRankCentralityAlgorithm<InlineGraph<Int, SimpleEdge<Int>>>(dampingFactor: 0.6, maxIterations: 2, tolerance: 0)
        let expected = try g.centrality(using: .pageRank(personalization: weights, dampingFactor: 0.6, maxIterations: 2, tolerance: 0))
        let actual = try g.centrality(using: .pageRank(dampingFactor: 0.6, maxIterations: 2).converging(to: 0).personalized(by: weights))
        #expect(actual.values == expected.values)
        var scores = DictionaryPropertyMap<Int, Double>(defaultValue: 0)
        let status = try g.centrality(storingIn: &scores, using: base.personalized(by: weights).observing { _ in })
        #expect(status.iterations == 2 && expected.values.allSatisfy { scores[$0.key] == $0.value })
        #expect(g.centrality(using: base).values != actual.values)
        let invalid = DictionaryPropertyMap<Int, Double>(defaultValue: 0)
        #expect(throws: PageRankError.invalidPersonalization) { try g.centrality(using: .pageRank().personalized(by: invalid)) }
    }

    private struct Audience: PropertyMap {
        subscript(vertex: Int) -> Double { vertex == 0 ? 1 : 0 }
    }

    @Test func personalizedConvergencePreservesWeights() throws {
        let graph = InlineGraph(edges: [(0, 1)])
        let weights = Audience()
        let result = try graph.centrality(using: .pageRank().personalized(by: weights).converging(to: 0.01))
        let expected = try graph.centrality(using: .pageRank(personalization: weights, tolerance: 0.01))
        #expect(result.values == expected.values)
    }
#endif
