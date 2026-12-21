#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct PageRankCancellationTests {
        private final class Scores: MutablePropertyMap {
            var reads = 0
            var written: [Int: Double] = [:]
            var writes = 0
            var cancelOnRead = false
            var cancelOnWrite = false

            subscript(vertex: Int) -> Double {
                get {
                    reads += 1
                    if cancelOnRead { withUnsafeCurrentTask { $0?.cancel() } }
                    return 1
                }
                set {
                    writes += 1
                    written[vertex] = newValue
                    if cancelOnWrite { withUnsafeCurrentTask { $0?.cancel() } }
                }
            }
        }

        private static func cycle() -> InlineGraph<Int, SimpleEdge<Int>> {
            InlineGraph(edges: [(0, 1), (1, 2), (2, 0)])
        }

        @Test(arguments: [1, 2, 3])
        func cancellationAtAnyIterationEventLeavesScoresUntouched(stop: Int) async {
            await Task {
                var scores = Scores()
                var events = 0
                let result = try? Self.cycle().withTaskCancellation { graph in
                    graph.centrality(
                        storingIn: &scores,
                        using: .pageRank().observing { _ in
                            events += 1
                            if events == stop { withUnsafeCurrentTask { $0?.cancel() } }
                        }
                    )
                }
                #expect(result == nil)
                #expect(events == stop)
                #expect(scores.writes == 0)
            }.value
        }

        @Test func cancellingAWeightLookupStopsBeforeOverwritingSharedStorage() async {
            await Task {
                var scores = Scores()
                scores.cancelOnRead = true
                let weights = scores
                let result = try? Self.cycle().withTaskCancellation { graph in
                    try graph.centrality(storingIn: &scores, using: .pageRank(personalization: weights))
                }
                #expect(result == nil)
                #expect(scores.reads == 1)
                #expect(scores.writes == 0)
            }.value
        }

        @Test func cancellingALinkStrengthStopsBeforePublishing() async {
            await Task {
                var scores = Scores()
                var reads = 0
                let result = try? Self.cycle().withTaskCancellation { graph in
                    graph.centrality(
                        storingIn: &scores,
                        using: .pageRank().weighted(
                            by: .edge { _ in
                                reads += 1
                                withUnsafeCurrentTask { $0?.cancel() }
                                return 1
                            }
                        )
                    )
                }
                #expect(result == nil)
                #expect(reads == 1)
                #expect(scores.writes == 0)
            }.value
        }

        @Test(arguments: [0, 10])
        func cancellationDuringPublicationStopsFurtherWrites(limit: Int) async {
            await Task {
                var scores = Scores()
                scores.cancelOnWrite = true
                let result = try? Self.cycle().withTaskCancellation { graph in
                    graph.centrality(storingIn: &scores, using: .pageRank(maxIterations: limit))
                }
                #expect(result == nil)
                #expect(scores.writes == 1)
            }.value
        }

        @Test func plainGraphsIgnoreTaskCancellation() async throws {
            try await Task {
                var scores = Scores()
                let weights = scores
                withUnsafeCurrentTask { $0?.cancel() }
                let status = try Self.cycle().centrality(storingIn: &scores, using: .pageRank(personalization: weights))
                #expect(status.converged && status.iterations == 1)
                #expect(scores.reads == 3 && scores.writes == 3)
                #expect(scores.written.values.allSatisfy { abs($0 - 1.0 / 3) < 1e-12 })
            }.value
        }
    }
#endif
