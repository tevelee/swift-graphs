#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct JohnsonPrecisionTests {
        @Test func unrelatedPotentialCannotEraseADirectCost() {
            let graph = WeightedGraph<Int, Double> {
                (0, 1, 1)
                (2, 1, -Double(1 << 53))
            }
            let table = graph.shortestPathsForAllPairs(using: .johnson(weight: .value))
            #expect(table.distance(from: 0, to: 1) == .finite(1))
            #expect(table.path(from: 0, to: 1, in: graph)?.vertices == [0, 1])
        }

        @Test func signedRoutesMatchDirectEnumeration() {
            let large = Float(1 << 24)
            let weights: [Float] = [-large, -2, -0.1, 0, 0.1, 1, large]
            for a in weights {
                for b in weights {
                    for direct in weights {
                        let graph = WeightedGraph<Int, Float> {
                            (0, 1, a)
                            (1, 2, b)
                            (0, 2, direct)
                            (3, 1, -large)
                        }
                        let table = graph.shortestPathsForAllPairs(using: .johnson(weight: .value))
                        let expected = min(a + b, direct)
                        #expect(table.distance(from: 0, to: 2) == .finite(expected))
                        let path = table.path(from: 0, to: 2, in: graph)
                        #expect(path?.edges.reduce(Float.zero) { $0 + graph[$1] } == expected)
                    }
                }
            }
        }

        @Test func roundedPrioritiesCanSettleTheWrongRouteFirst() {
            // At 2^54, adding 2 rounds down and adding 3 rounds up.
            // Vertex 1 comes off the heap before the better route via 2.
            let graph = WeightedGraph<Int, Double> {
                (0, 1, 2)
                (0, 2, 3)
                (2, 1, -2)
                (1, 3, 1)
                (4, 2, -Double(1 << 54))
            }
            let table = graph.shortestPathsForAllPairs(using: .johnson(weight: .value))
            #expect(table.distance(from: 0, to: 1) == .finite(1))
            #expect(table.distance(from: 0, to: 3) == .finite(2))
            #expect(table.path(from: 0, to: 3, in: graph)?.vertices == [0, 2, 1, 3])
            #expect(table.distance(from: 3, to: 0) == .infinite)
        }
    }
#endif
