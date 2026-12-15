#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    @Test func rootRestrictsPrimToOneComponent() {
        let graph = InlineGraph(edges: [(0, 1), (2, 3)])
        let tree = graph.minimumSpanningTree(using: .prim(weight: .uniform(3)).startingAt(2))
        #expect(tree.vertices == [2, 3] && tree.totalWeight == 3)
        #expect(graph.minimumSpanningTree(using: .prim(weight: .uniform(3))).totalWeight == 6)
    }
#endif
