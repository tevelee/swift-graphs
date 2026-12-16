#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    @Test func rootRestrictsPrimToOneComponent() throws {
        let graph = InlineGraph(edges: [(0, 1), (2, 3)])
        let tree = try #require(graph.minimumSpanningTree(using: .prim(weight: .uniform(3)).startingAt(2)))
        #expect(Set(tree.vertices()) == [2, 3] && tree.totalWeight == 3)
        #expect(graph.minimumSpanningForest(using: .prim(weight: .uniform(3))).totalWeight == 6)
    }
#endif
