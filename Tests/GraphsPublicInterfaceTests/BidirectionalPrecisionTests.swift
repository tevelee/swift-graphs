#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct BidirectionalPrecisionTests {
        @Test(arguments: [false, true])
        func roundingCanChangeTheWinningRoute(shortcut: Bool) {
            // At 2^53 each individual unit rounds down, but grouping the
            // last four units before adding them to the prefix changes the sum.
            let prefix = Double(1 << 53)
            let graph = WeightedGraph<Int, Double> {
                (0, 1, prefix)
                (1, 2, 1)
                (2, 3, 1)
                (3, 4, 1)
                (4, 5, 1)
                if shortcut { (0, 5, prefix + 2) }
            }
            let search = BidirectionalDijkstra(on: graph, edgeWeight: .nonnegative(.value))
            var visited: [Int] = []
            let result = search.shortestPath(
                from: 0,
                to: 5,
                observation: .init { event in
                    if case .vertexExamined(let visit) = event, visit.direction == .forward {
                        visited.append(visit.vertex)
                    }
                }
            )
            #expect(visited == Array(0 ... 5))
            #expect(result.meetingVertex == 5)
            let optimum = graph.shortestPath(from: 0, to: 5, using: .dijkstra())
            #expect(optimum?.vertices == Array(0 ... 5))
            #expect(result.path?.vertices == optimum?.vertices)
            #expect(result.totalDistance == .finite(prefix))
            #expect(result.path?.edges.reduce(0.0) { $0 + graph[$1] } == prefix)
            #expect(graph.shortestPath(from: 0, to: 5, using: .bidirectionalDijkstra())?.vertices == optimum?.vertices)
        }

        @Test
        func exactFractionalCostsStillMeetInTheMiddle() {
            let graph = WeightedGraph<Int, Double> {
                (0, 1, 0.25)
                (1, 2, 0.25)
                (2, 3, 0.25)
                (3, 4, 0.25)
            }
            let search = BidirectionalDijkstra(on: graph, edgeWeight: .nonnegative(.value))
            let result = search.shortestPath(from: 0, to: 4)
            #expect(result.meetingVertex == 2)
            #expect(result.totalDistance == .finite(1))
        }

        @Test
        func competingRoutesMatchTravelOrder() {
            let half = Float(1 << 23)
            let weights: [Float] = [0, 0.1, 0.2, 1, half, half + 1, 2 * half]
            for a in weights {
                for b in weights {
                    for c in weights {
                        let expected = (a + b) + c
                        let graph = WeightedGraph<Int, Float> {
                            (0, 1, a)
                            (1, 2, b)
                            (2, 3, c)
                            (0, 3, expected.nextUp)
                        }
                        let search = BidirectionalDijkstra(on: graph, edgeWeight: .nonnegative(.value))
                        let result = search.shortestPath(from: 0, to: 3)
                        #expect(result.totalDistance == .finite(expected), "Weights \(a), \(b), \(c)")
                        #expect(result.path?.vertices == [0, 1, 2, 3])
                    }
                }
            }
        }
    }
#endif
