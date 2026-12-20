#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct HierarchyPrecisionTests {
        @Test(arguments: [[5, 4, 3, 2, 1, 0], [5, 3, 2, 1, 0, 4], [0, 1, 2, 3, 4, 5]])
        func travelOrderSurvivesContractionAndRestore(ranks: [Int]) {
            let prefix = Double(1 << 53)
            let graph = WeightedGraph<Int, Double> {
                (0, 1, prefix)
                (1, 2, 1)
                (2, 3, 1)
                (3, 4, 1)
                (4, 5, 1)
                (0, 5, prefix + 2)
            }
            let prepared = graph.contractionHierarchy(weight: .nonnegative(.value), vertexRank: { ranks[$0] })
            let restored = ContractionHierarchy.restore(from: prepared.snapshot(), graph: graph, weight: .nonnegative(.value))
            for hierarchy in [prepared, restored] {
                let route = hierarchy.shortestPath(from: 0, to: 5)
                #expect(route?.vertices == Array(0 ... 5))
                #expect(hierarchy.shortestDistance(from: 0, to: 5) == prefix)
                #expect(route?.edges.reduce(0.0) { $0 + graph[$1] } == prefix)
                #expect(hierarchy.shortestDistance(from: 5, to: 0) == nil)
                #expect(hierarchy.shortestPath(from: 5, to: 0) == nil)
            }
        }
    }
#endif
