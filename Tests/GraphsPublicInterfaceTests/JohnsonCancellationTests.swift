#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct JohnsonCancellationTests {
        private final class Probe {
            var armed = false
            var additions = 0
            var lateEvents = 0

            func add() {
                guard armed else { return }
                additions += 1
                if additions == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }

        private struct Distance: Comparable, AdditiveArithmetic {
            let value: Int
            let probe: Probe?

            static var zero: Self { Self(value: 0, probe: nil) }
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }
            static func + (lhs: Self, rhs: Self) -> Self {
                let probe = lhs.probe ?? rhs.probe
                probe?.add()
                return Self(value: lhs.value + rhs.value, probe: probe)
            }

            static func - (lhs: Self, rhs: Self) -> Self {
                Self(value: lhs.value - rhs.value, probe: lhs.probe ?? rhs.probe)
            }
        }

        @Test(arguments: [false, true])
        func cancellationInsideCapturedRow(reweighting: Bool) async {
            await Task {
                let graph = InlineGraph(edges: (1 ... 256).map { (0, $0) })
                let probe = Probe()
                _ = try? graph.withTaskCancellation { view in
                    let weight = Distance(value: 1, probe: probe)
                    let result = view.shortestPathsForAllPairs(
                        using: .johnson(weight: .uniform(weight)).observing { event in
                            if Task.isCancelled { probe.lateEvents += 1 }
                            switch event {
                                case .edgeReweighted where reweighting: probe.armed = true
                                case .dijkstraStarted where !reweighting: probe.armed = true
                                default: break
                            }
                        }
                    )
                    #expect(result.distances.isEmpty && result.predecessors.isEmpty)
                }
                #expect(Task.isCancelled)
                #expect(probe.additions == 1)
                #expect(probe.lateEvents == 0)
            }.value
        }
    }
#endif
