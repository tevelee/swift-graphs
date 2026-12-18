#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct CommunityCancellationTests {
        typealias Input = SinglePassColoringTests.Input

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
                    let strategy = LouvainCommunityDetectionAlgorithm<CancellableGraphView<Input>>()
                        .ordered(using: .sorted(by: <).observing { _ in record("order") })
                        .weighted(
                            by: .edge { _ in
                                record("strength")
                                return 1
                            }
                        )
                    let partial = graph.detectCommunities(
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
                let plain = Input(input.arcs).detectCommunities()
                #expect(plain.communities == [[2, 0], [3, 1]])
                #expect(plain.modularity == 0.5)
            }.value
        }
    }
#endif
