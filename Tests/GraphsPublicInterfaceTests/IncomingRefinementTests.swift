#if !GRAPHS_USES_TRAITS || GRAPHS_ISOMORPHISM
    import Graphs
    import Testing

    @Test func refinementIncludesIncomingEdgesAndKeepsIterationLimit() {
        let graph = InlineGraph(edges: [(0, 2), (1, 2), (2, 3), (3, 3)])
        var iterations = 0
        let mapping = graph.findIsomorphism(
            to: graph,
            using: .weisfeilerLehman(maxIterations: 1).includingIncomingEdges().observing { event in
                if case .iterationCompleted = event { iterations += 1 }
            }
        )
        #expect(iterations == 2)
        #expect(mapping == graph.findIsomorphism(to: graph, using: .enhancedWeisfeilerLehman(maxIterations: 1)))
        let other = InlineGraph(edges: [(0, 1), (1, 2), (2, 3), (3, 0)])
        #expect(!graph.isIsomorphic(to: other, using: .weisfeilerLehman().includingIncomingEdges()))
    }
#endif
