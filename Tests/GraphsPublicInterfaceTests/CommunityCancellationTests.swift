#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct CommunityCancellationTests {
        typealias Input = SinglePassColoringTests.Input

        private struct Vertex: Hashable {
            let id: Int
            let onHash: (Int) -> Void

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) {
                onHash(id)
                hasher.combine(id)
            }
        }

        @Test(arguments: [0, 95])
        func cancellationWhileIndexingTheFinalPartition(stop: Int) async throws {
            try await Task {
                var indexing = false
                var lateHashes = 0
                let vertices = (0 ..< 96).map { id in
                    Vertex(id: id) { key in
                        guard indexing else { return }
                        if key == stop {
                            withUnsafeCurrentTask { $0?.cancel() }
                        } else if Task.isCancelled {
                            lateHashes += 1
                        }
                    }
                }
                // Two disjoint pairs give a nonzero score that cancellation must discard.
                let graph = InlineGraph(vertices: vertices) { vertex in
                    vertex.id < 4 ? [vertices[vertex.id ^ 1]] : []
                }
                var score: Double?
                let view = try graph.withTaskCancellation { $0 }
                let result = view.communities(
                    using: .louvain().observing { event in
                        if case .iterationCompleted(_, let modularity) = event {
                            score = modularity
                            indexing = true
                        }
                    }
                )
                #expect(score == 0.5)
                #expect(Task.isCancelled)
                #expect(lateHashes == 0)
                #expect(result.communities.isEmpty && result.vertexToCommunity.isEmpty)
                #expect(result.modularity == 0)
            }.value
        }

        /// Whole communities join after the single moves, and each of their vertices reports a move.
        @Test func stopAtAnyEventWhileCommunitiesJoin() async {
            let path = InlineGraph(vertices: Array(0 ..< 12)) { v in [v - 1, v + 1].filter { (0 ..< 12).contains($0) } }
            func events(stop: Int) async -> Int {
                await Task {
                    var count = 0
                    let result = try? path.withTaskCancellation { graph in
                        let partial = graph.communities(
                            using: .louvain().observing { _ in
                                count += 1
                                if count == stop { withUnsafeCurrentTask { $0?.cancel() } }
                            }
                        )
                        #expect(partial.communityCount == (count < stop ? 3 : 0))
                        return partial
                    }
                    #expect((result == nil) == (count >= stop))
                    return count
                }.value
            }
            let total = await events(stop: .max)
            for stop in 1 ... total {
                #expect(await events(stop: stop) == stop)
            }
        }

        @Test(arguments: ["before", "order", "strength", "phase", "move", "iteration", "improvement", "converged"])
        func stopAtTheCancellingCallback(stop: String) async {
            await Task {
                let input = Input([(2, 0), (0, 2), (3, 1), (1, 3)])
                var calls: [String] = []
                func record(_ call: String) {
                    calls.append(call)
                    if call == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
                let result = try? input.withTaskCancellation { graph in
                    record("before")
                    let strategy = Louvain<CancellableGraphView<Input>>()
                        .ordered(using: .sorted(by: <).observing { _ in record("order") })
                        .weighted(
                            by: .edge { _ in
                                record("strength")
                                return 1
                            }
                        )
                    let partial = graph.communities(
                        using: strategy.observing { event in
                            switch event {
                                case .phaseStarted: record("phase")
                                case .vertexMoved: record("move")
                                case .iterationCompleted(let phase, _): record(phase == 0 ? "iteration" : "converged")
                                case .modularityImproved: record("improvement")
                            }
                        }
                    )
                    #expect(partial.communities.isEmpty)
                    #expect(partial.modularity == 0)
                    return partial
                }
                #expect(result == nil)
                #expect(calls.last == stop && calls.filter { $0 == stop }.count == 1)
                if stop == "before" { #expect(input.listings == 0) }
                if stop == "before" || stop == "order" { #expect(input.rows.isEmpty) }
                if stop == "strength" { #expect(input.rows == [2]) }

                // Opting out in the same cancelled task still computes the full partition.
                let plain = Input(input.arcs).communities()
                #expect(plain.communities == [[2, 0], [3, 1]])
                #expect(plain.modularity == 0.5)
            }.value
        }
    }
#endif
