#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    @Test func welshPowellExaminesEdgesOfCandidatesForTheFirstColor() {
        // The center has the highest degree. Both leaves must reject its color.
        let graph = InlineGraph(edges: [(1, 0), (2, 0)])
        var examined: [SimpleEdge<Int>] = []
        let result = graph.colorGraph(
            using: .welshPowell().observing(.edgeExamined) { examined.append($0) }
        )

        #expect(result.colorCount == 2)
        #expect(Set(examined) == Set(graph.edges()))
    }
#endif
