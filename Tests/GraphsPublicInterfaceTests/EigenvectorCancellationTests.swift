#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct EigenvectorCancellationTests {
        typealias Input = EigenvectorRowTests.Input
        typealias Strategy = EigenvectorCentrality<CancellableGraphView<Input>>

        enum Stop: CaseIterable {
            case start, source, strength, finish, convergence
        }

        @Test(arguments: Stop.allCases)
        func interruptionDiscardsScoresAndStopsCallbacks(stop: Stop) async {
            await Task {
                let input = Input()
                var events: [Stop] = []
                var reads = 0
                func cancel(_ point: Stop) {
                    if point == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
                input.onSource = { cancel(.source) }
                let strategy = Strategy(tolerance: 2)
                    .weighted(
                        by: .edge { _ in
                            reads += 1
                            cancel(.strength)
                            return 1
                        }
                    )
                    .observing { event in
                        switch event {
                            case .iterationStarted: events.append(.start)
                            case .iterationFinished: events.append(.finish)
                            case .converged: events.append(.convergence)
                        }
                        if let point = events.last { cancel(point) }
                    }
                let completed = try? input.withTaskCancellation { graph in
                    let result = graph.centrality(using: strategy)
                    #expect(!result.isComplete)
                    #expect(result.values.isEmpty)
                    return true
                }
                #expect(completed == nil)
                switch stop {
                    case .start:
                        #expect(events == [.start] && input.incoming.isEmpty && reads == 0)
                    case .source, .strength:
                        #expect(events == [.start])
                        #expect(input.incoming == [2] && input.sources == [4])
                        #expect(reads == (stop == .source ? 0 : 1))
                    case .finish: #expect(events == [.start, .finish])
                    case .convergence:
                        // Vertex 3 is isolated. It loses its initial score on the first step.
                        #expect(events == [.start, .finish, .start, .finish, .convergence])
                        #expect(reads == input.arcs.count)
                }
                // A cancelled task can still run an ordinary, non-opting-in graph.
                #expect(Input().centrality(using: .eigenvector()).values[0] == 1)
            }.value
        }

        @Test func unweightedStartCanStopBeforeIndexing() async {
            await Task {
                let input = Input()
                var calls = 0
                let completed = try? input.withTaskCancellation { graph in
                    _ = graph.centrality(
                        using: .eigenvector().observing { _ in
                            calls += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    )
                    return true
                }
                #expect(completed == nil && calls == 1)
                #expect(input.incoming.isEmpty)
            }.value
        }
    }
#endif
