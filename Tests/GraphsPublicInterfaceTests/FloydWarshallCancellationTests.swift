#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct FloydWarshallCancellationTests {
        private struct Distance: Comparable, AdditiveArithmetic {
            let value: Int
            let onPositiveSum: (() -> Void)?

            static var zero: Self { Self(value: 0, onPositiveSum: nil) }
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }

            static func + (lhs: Self, rhs: Self) -> Self {
                let callback = lhs.onPositiveSum ?? rhs.onPositiveSum
                if lhs.value > 0, rhs.value > 0 { callback?() }
                return Self(value: lhs.value + rhs.value, onPositiveSum: callback)
            }

            static func - (lhs: Self, rhs: Self) -> Self {
                Self(value: lhs.value - rhs.value, onPositiveSum: lhs.onPositiveSum ?? rhs.onPositiveSum)
            }
        }

        @Test(arguments: [false, true])
        func sparseRowsUseBothEndsAfterEarlierRelaxations(cancel: Bool) async throws {
            try await Task {
                // Row 64 gains both 0 and 130 through vertex 1, in reverse incidence order.
                let graph = InlineGraph(vertices: 0 ... 131) { vertex -> [Int] in
                    switch vertex {
                        case 1: [130, 0]
                        case 64: [1]
                        case 100: [64]
                        default: []
                    }
                }
                let view = try graph.withTaskCancellation { $0 }
                var updates: [Int] = []
                var completed: [Int] = []
                let table = view.shortestPathsForAllPairs(
                    using: .floydWarshall(weight: .uniform(1)).observing { event in
                        switch event {
                            case .distanceUpdated(let update) where update.source == 100:
                                updates.append(update.destination)
                                if cancel && update.destination == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                            case .intermediateVertexCompleted(let index): completed.append(index)
                            default: break
                        }
                    }
                )
                if cancel {
                    #expect(Task.isCancelled && table.distances.isEmpty && table.predecessors.isEmpty)
                    #expect(updates == [64, 0, 1])
                    #expect(completed == Array(0 ..< 64))
                } else {
                    #expect(updates == [64, 0, 1, 130])
                    #expect(completed == Array(0 ... 131))
                    #expect(table.path(from: 100, to: 0, in: graph)?.vertices == [100, 64, 1, 0])
                    #expect(table.path(from: 100, to: 130, in: graph)?.vertices == [100, 64, 1, 130])
                    #expect(table.distance(from: 100, to: 65) == .infinite)
                }
            }.value
        }

        enum Trigger: CaseIterable, Sendable {
            case addition, observedAddition, observer
        }

        @Test(arguments: Trigger.allCases)
        func cancellationStopsTheCurrentMatrixRow(_ trigger: Trigger) async {
            await Task {
                // Through vertex 1 the first update to 0 → 2 leaves 254 destinations in the same row.
                let graph = InlineGraph(edges: [(0, 1)] + (2 ... 256).map { (1, $0) })
                var lateAdditions = 0
                var lateEvents = 0
                let cost = Distance(value: 1) {
                    if Task.isCancelled { lateAdditions += 1 }
                    if trigger != .observer { withUnsafeCurrentTask { $0?.cancel() } }
                }
                _ = try? graph.withTaskCancellation { view in
                    if trigger == .addition {
                        let table = view.shortestPathsForAllPairs(using: .floydWarshall(weight: .uniform(cost)))
                        #expect(table.distances.isEmpty && table.predecessors.isEmpty)
                        return
                    }
                    let table = view.shortestPathsForAllPairs(
                        using: .floydWarshall(weight: .uniform(cost)).observing { event in
                            if Task.isCancelled { lateEvents += 1 }
                            if trigger == .observer, case .distanceUpdated(let update) = event, update.source == 0, update.destination == 2 {
                                withUnsafeCurrentTask { $0?.cancel() }
                            }
                        }
                    )
                    #expect(table.distances.isEmpty && table.predecessors.isEmpty)
                }
                #expect(Task.isCancelled)
                #expect(lateAdditions == 0)
                #expect(lateEvents == 0)
            }.value
        }
    }
#endif
