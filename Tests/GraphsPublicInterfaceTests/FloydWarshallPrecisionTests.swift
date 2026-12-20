#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct FloydWarshallPrecisionTests {
        @Test(arguments: [Array(0 ... 5), Array((0 ... 5).reversed())], [false, true])
        func routesDoNotDependOnIntermediateOrder(order: [Int], direct: Bool) {
            let prefix = Double(1 << 53)
            let graph = WeightedGraph<Int, Double>(vertices: order) {
                (0, 1, prefix)
                (1, 2, 1)
                (2, 3, 1)
                (3, 4, 1)
                (4, 5, 1)
                if direct { (0, 5, prefix + 2) }
            }
            let table = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: .value))
            let route = table.path(from: 0, to: 5, in: graph)
            #expect(table.distance(from: 0, to: 5) == .finite(prefix))
            #expect(route?.vertices == Array(0 ... 5))
            #expect(route?.edges.reduce(0.0) { $0 + graph[$1] } == prefix)
        }

        @Test func correctionsReachObserversWithoutRepricingParallelEdges() {
            let prefix = Float(1 << 24)
            let graph = WeightedGraph<Int, Float>(vertices: [3, 2, 1, 0]) {
                (0, 1, prefix)
                (1, 2, 7)
                (1, 2, 3)
                (2, 3, 3)
            }
            var reads = 0
            let weight = CostDefinition<WeightedGraph<Int, Float>, Float> { edge, input in
                reads += 1
                return input[edge]
            }
            var updates: [Cost<Float>] = []
            let search = FloydWarshall(on: graph, edgeWeight: weight)
            let table = search.shortestPathsForAllPairs(
                observation: .init { event in
                    if case .distanceUpdated(let update) = event, update.source == 0, update.destination == 3 {
                        updates.append(update.distance)
                    }
                }
            )
            // Each addition of three rounds up to four when performed in travel order.
            #expect(updates.last == .finite(prefix + 8))
            #expect(table.distance(from: 0, to: 3) == .finite(prefix + 8))
            #expect(table.path(from: 0, to: 3, in: graph)?.edges.map { graph[$0] } == [prefix, 3, 3])
            #expect(reads == 4)
        }

        @Test func aSignedSuffixCanLoseCancellation() {
            let prefix = Float(1 << 24)
            let graph = WeightedGraph<Int, Float>(vertices: [3, 2, 1, 0]) {
                (0, 1, prefix)
                (1, 2, 1)
                (2, 3, -prefix)
            }
            let table = graph.shortestPathsForAllPairs(using: .floydWarshall(weight: .value))
            #expect(table.distance(from: 0, to: 3) == .finite(0))
        }
    }
#endif
