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
            var visited: [Int] = []
            var meetings: [(vertex: Int, distance: Cost<Double>)] = []
            let path = graph.shortestPath(
                from: 0,
                to: 5,
                using: .bidirectionalDijkstra(weight: .nonnegative(.value)).observing { event in
                    switch event {
                        case .vertexExamined(let visit) where visit.direction == .forward: visited.append(visit.vertex)
                        case .meetingFound(let meeting): meetings.append((meeting.vertex, meeting.distance))
                        default: break
                    }
                }
            )
            #expect(visited == Array(0 ... 5))
            #expect(meetings.last?.vertex == 5)
            #expect(meetings.last?.distance == .finite(prefix))
            let optimum = graph.shortestPath(from: 0, to: 5, using: .dijkstra(weight: .nonnegative(.value)))
            #expect(optimum?.vertices == Array(0 ... 5))
            #expect(path?.vertices == optimum?.vertices)
            #expect(path?.edges.reduce(0.0) { $0 + graph[$1] } == prefix)
        }

        @Test
        func exactFractionalCostsStillMeetInTheMiddle() {
            let graph = WeightedGraph<Int, Double> {
                (0, 1, 0.25)
                (1, 2, 0.25)
                (2, 3, 0.25)
                (3, 4, 0.25)
            }
            var meetings: [(vertex: Int, distance: Cost<Double>)] = []
            let path = graph.shortestPath(
                from: 0,
                to: 4,
                using: .bidirectionalDijkstra(weight: .nonnegative(.value)).observing {
                    if case .meetingFound(let meeting) = $0 { meetings.append((meeting.vertex, meeting.distance)) }
                }
            )
            #expect(path?.vertices == [0, 1, 2, 3, 4])
            #expect(meetings.last?.vertex == 2)
            #expect(meetings.last?.distance == .finite(1))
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
                        let path = graph.shortestPath(from: 0, to: 3, using: .bidirectionalDijkstra(weight: .nonnegative(.value)))
                        let total = path?.edges.reduce(Float(0)) { $0 + graph[$1] }
                        #expect(total == expected, "Weights \(a), \(b), \(c)")
                        #expect(path?.vertices == [0, 1, 2, 3])
                    }
                }
            }
        }

        /// Connects each vertex of a square grid to its neighbors in both directions.
        private func grid(side: Int, cost: (_ source: Int, _ destination: Int) -> Double) -> WeightedGraph<Int, Double> {
            var graph = WeightedGraph<Int, Double>()
            for vertex in 0 ..< side * side {
                for (next, exists) in [(vertex + 1, vertex % side + 1 < side), (vertex + side, vertex + side < side * side)] where exists {
                    graph.addEdge(from: vertex, to: next, value: cost(vertex, next))
                    graph.addEdge(from: next, to: vertex, value: cost(next, vertex))
                }
            }
            return graph
        }

        @Test
        func nearTiesOnAGridMatchDijkstra() {
            // Routes with the same number of steps differ by a few units in the last place, so which one
            // is cheapest depends on the order of the additions.
            let graph = grid(side: 6) { source, destination in 1 + Double((source * 7 + destination * 3) % 10) * .ulpOfOne }
            for source in graph.vertices() {
                let distances = graph.shortestPaths(from: source, using: .dijkstra(weight: .nonnegative(.value)))
                for destination in graph.vertices() {
                    let path = graph.shortestPath(from: source, to: destination, using: .bidirectionalDijkstra(weight: .nonnegative(.value)))
                    let total = path?.edges.reduce(0.0) { $0 + graph[$1] }
                    #expect(total.map(Cost.finite) == distances.distance(to: destination), "\(source) → \(destination)")
                }
            }
        }

        @Test
        func decimalCostsStillSearchFromBothEnds() {
            // Sums of these costs round. Only vertices that can still be on the cheapest route need a second look.
            let graph = grid(side: 41) { source, destination in 0.1 + Double((source * 5 + destination * 3) % 7) / 100 }
            let (source, destination) = (20 * 41 + 10, 20 * 41 + 30)
            var visits = (forward: 0, backward: 0, dijkstra: 0)
            let path = graph.shortestPath(
                from: source,
                to: destination,
                using: .bidirectionalDijkstra(weight: .nonnegative(.value)).observing(.vertexExamined) {
                    if $0.direction == .forward { visits.forward += 1 } else { visits.backward += 1 }
                }
            )
            let expected = graph.shortestPath(
                from: source,
                to: destination,
                using: .dijkstra(weight: .nonnegative(.value)).observing(.vertexExamined) { _ in visits.dijkstra += 1 }
            )
            func total(_ path: GraphPath<Int, KeyedEdge<Int>>?) -> Double? { path?.edges.reduce(0.0) { $0 + graph[$1] } }
            #expect(total(path) == total(expected))
            #expect(visits.backward > 0)
            #expect(visits.forward + visits.backward < visits.dijkstra * 2 / 3, "\(visits)")
        }
    }
#endif
