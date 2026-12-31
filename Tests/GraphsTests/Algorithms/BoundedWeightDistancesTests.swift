#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    private struct BoundedWeightDistancesTests {
        @Test func aCheaperRouteCanReplaceAnEarlierDiscovery() {
            let edges = [0: [1, 2], 1: [3], 2: [1], 3: [4], 4: [2]]
            let graph = LazyIncidenceGraph { (vertex: Int) in edges[vertex, default: []] }
            var distances = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
            graph.shortestDistances(
                from: 0,
                storingIn: &distances,
                using: .dial(
                    maximumEdgeWeight: 3,
                    weight: .edge { edge in
                        switch (edge.source, edge.destination) {
                            case (0, 1), (1, 3), (3, 4): 3
                            case (0, 2): 1
                            default: 0
                        }
                    }
                )
            )
            #expect([0, 1, 2, 3, 4, 5].map { distances[$0] } == [0, 1, 1, 4, 7, nil])
        }

        @Test func allZeroWeightsShareOneBucket() {
            let graph = LazyIncidenceGraph { (vertex: Int) in [1 - vertex] }
            let distances = graph.shortestDistances(from: 0, using: .dial(maximumEdgeWeight: 0, weight: .uniform(0)))
            #expect(distances[0] == 0)
            #expect(distances[1] == 0)
        }
    }
#endif
