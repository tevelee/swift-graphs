#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct StopRouteCancellationTests {
        private final class Stop: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Stop, rhs: Stop) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                onHash?()
                hasher.combine(ObjectIdentifier(self))
            }
        }

        @Test func cancellationWhileRemovingDuplicatesStopsBeforeTheNextStop() async {
            await Task {
                let source = Stop()
                let first = Stop()
                let second = Stop()
                let graph = InlineGraph(edges: [(source, first), (first, second)])
                var laterHashes = 0
                first.onHash = { withUnsafeCurrentTask { $0?.cancel() } }
                second.onHash = { laterHashes += 1 }

                let finished: Void? = try? graph.withTaskCancellation { view in
                    #expect(view.shortestRoute(from: source, visiting: [first, second]) == nil)
                }
                #expect(finished == nil)
                #expect(laterHashes == 0)
                #expect(graph.shortestRoute(from: source, visiting: [first, second])?.cost == 2)
            }.value
        }

        @Test func anInterruptedLegIsNotReportedAsUnreachable() async {
            await Task {
                let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
                    withUnsafeCurrentTask { $0?.cancel() }
                    return [vertex + 1]
                }
                var measured: [StopLeg<Int, Int>] = []
                let finished: Void? = try? graph.withTaskCancellation { view in
                    let route = view.shortestRoute(
                        from: 0,
                        to: 2,
                        visiting: [1],
                        using: .heldKarp(using: .bfs()).observing { event in
                            if case .legMeasured(let leg) = event { measured.append(leg) }
                        }
                    )
                    #expect(route == nil)
                }
                #expect(finished == nil)
                #expect(measured.isEmpty)
            }.value
        }

        @Test func cancellingTheSelectedOrderDiscardsEvenAZeroLegRoute() async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1)])
                let finished: Void? = try? graph.withTaskCancellation { view in
                    let route = view.shortestRoute(
                        from: 0,
                        visiting: [],
                        using: .heldKarp(using: .bfs()).observing { event in
                            if case .orderSelected = event { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    )
                    #expect(route == nil)
                }
                #expect(finished == nil)
            }.value
        }

        @Test func cancellingTheFirstOrderSkipsTheSecondStart() async {
            await Task {
                let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
                var starts = 0
                func solve<G: IncidenceGraph>(_ graph: G) -> Int? where G.VertexDescriptor == Int {
                    let strategy = TwoOpt(using: BreadthFirstSearch<G>()).observing { event in
                        guard case .orderStarted = event else { return }
                        starts += 1
                        withUnsafeCurrentTask { $0?.cancel() }
                    }
                    return graph.shortestRoute(from: 0, visiting: [1, 2], using: strategy)?.cost
                }
                let finished: Void? = try? graph.withTaskCancellation { view in
                    #expect(solve(view) == nil)
                }
                #expect(finished == nil)
                #expect(starts == 1)
                starts = 0
                #expect(solve(graph) == 2)
                #expect(starts == 2)
            }.value
        }
    }
#endif
