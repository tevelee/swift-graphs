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
                using: .bidirectionalDijkstra().observing { event in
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
            let optimum = graph.shortestPath(from: 0, to: 5, using: .dijkstra())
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
                using: .bidirectionalDijkstra().observing {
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
                        let path = graph.shortestPath(from: 0, to: 3, using: .bidirectionalDijkstra())
                        let total = path?.edges.reduce(Float(0)) { $0 + graph[$1] }
                        #expect(total == expected, "Weights \(a), \(b), \(c)")
                        #expect(path?.vertices == [0, 1, 2, 3])
                    }
                }
            }
        }
    }
#endif
