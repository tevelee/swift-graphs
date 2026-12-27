#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct FrontierComparisonTests {
        enum Stop: CaseIterable, Sendable {
            case order, equality
        }

        // Interrupt only comparisons between two proposed distances. The zero
        // cost at the source and nonnegative weight checks run normally.
        private struct Fare: AdditiveArithmetic, Comparable {
            let value: Int
            let stop: Stop?
            static let zero = Self(value: 0, stop: nil)

            static func + (lhs: Self, rhs: Self) -> Self {
                Self(value: lhs.value + rhs.value, stop: rhs.stop)
            }

            static func - (lhs: Self, rhs: Self) -> Self {
                Self(value: lhs.value - rhs.value, stop: lhs.stop)
            }

            static func < (lhs: Self, rhs: Self) -> Bool {
                if lhs.value > 0, rhs.value > 0, lhs.stop == .order { withUnsafeCurrentTask { $0?.cancel() } }
                return lhs.value < rhs.value
            }

            static func == (lhs: Self, rhs: Self) -> Bool {
                if lhs.value > 0, rhs.value > 0, lhs.stop == .equality { withUnsafeCurrentTask { $0?.cancel() } }
                return lhs.value == rhs.value
            }
        }

        private struct Distances: MutablePropertyMap {
            var values: [Int: Fare] = [:]
            var writes: [Int] = []

            subscript(vertex: Int) -> Fare? {
                get { values[vertex] }
                set {
                    if let newValue { writes.append(newValue.value) }
                    values[vertex] = newValue
                }
            }
        }

        @Test(arguments: [1, 2, 3])
        func comparingAnOfferStopsBeforeWritingOrReportingIt(_ second: Int) async throws {
            try await Task {
                let input = WeightedGraph<Int, Int> {
                    (0, 1, 2)
                    (0, 1, second)
                }
                let graph = try input.withTaskCancellation { $0 }
                var distances = Distances()
                var lateEvents = 0
                let complete = graph.shortestDistances(
                    from: 0,
                    storingIn: &distances,
                    using: .dijkstra(weight: .edge { Nonnegative(Fare(value: input[$0], stop: .order)) })
                        .observing { _ in if Task.isCancelled { lateEvents += 1 } }
                )
                #expect(Task.isCancelled && !complete)
                #expect(lateEvents == 0)
                #expect(distances.writes == [0, 2])
                #expect(distances.values.mapValues(\.value) == [0: 0])
            }.value
        }

        @Test(arguments: Stop.allCases, [false, true])
        func allPredecessorsStopBeforeReportingATieOrSettlingTheNextVertex(_ stop: Stop, parallel: Bool) async throws {
            try await Task {
                let input = WeightedGraph<Int, Int> {
                    (0, 1, 2)
                    if parallel { (0, 1, 2) }
                }
                let graph = try input.withTaskCancellation { $0 }
                var lateEvents = 0
                let saved = graph.shortestPaths(
                    from: 0,
                    using: .dijkstra(weight: .edge { Nonnegative(Fare(value: input[$0], stop: stop)) })
                        .recordingAllPredecessors()
                        .observing { _ in if Task.isCancelled { lateEvents += 1 } }
                )
                let cancelled = parallel || stop == .equality
                #expect(Task.isCancelled == cancelled)
                #expect(saved.isComplete == !cancelled)
                #expect(lateEvents == 0)
            }.value
        }

        @Test(arguments: [false, true])
        func cancellationAtAStaleEntrySkipsTheNextLabel(widest: Bool) async throws {
            struct Strength: Comparable {
                let value: Int
                let compared: (Int, Int) -> Void
                static func == (lhs: Self, rhs: Self) -> Bool {
                    lhs.compared(lhs.value, rhs.value)
                    return lhs.value == rhs.value
                }
                static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }
            }

            try await Task {
                // Improving the first edge leaves its old priority between
                // the two final labels, for either ordering of the heap.
                let input = WeightedGraph<Int, Int> {
                    (0, 1, 2)
                    (0, 1, widest ? 3 : 1)
                    (0, 2, widest ? 1 : 3)
                }
                let graph = try input.withTaskCancellation { $0 }
                var lateReads = 0
                let weight = CostDefinition<CancellableGraphView<WeightedGraph<Int, Int>>, Strength>.edge { edge in
                    Strength(value: input[edge]) { known, queued in
                        if Task.isCancelled { lateReads += 1 }
                        if queued == 2 && known != queued { withUnsafeCurrentTask { $0?.cancel() } }
                    }
                }
                let path =
                    widest
                    ? graph.shortestPath(from: 0, to: 2, using: .widest(weight: weight))
                    : graph.shortestPath(from: 0, to: 2, using: .minimax(weight: weight))
                #expect(Task.isCancelled && path == nil)
                #expect(lateReads == 0)
            }.value
        }
    }
#endif
