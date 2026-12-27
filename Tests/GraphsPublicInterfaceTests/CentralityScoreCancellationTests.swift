#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct CentralityScoreCancellationTests {
        private final class Vertex: Hashable {
            var onHash: (() -> Void)?

            static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                onHash?()
                hasher.combine(ObjectIdentifier(self))
            }
        }

        private struct Islands: BidirectionalGraph, VertexListGraph {
            let listing: [Vertex]
            func vertices() -> [Vertex] { listing }
            func outgoingEdges(of vertex: Vertex) -> [Int] { [] }
            func incomingEdges(of vertex: Vertex) -> [Int] { [] }
            func source(of edge: Int) -> Vertex? { nil }
            func destination(of edge: Int) -> Vertex? { nil }
        }

        enum Measure: CaseIterable, Sendable {
            case degree, closeness, betweenness, predecessors, eigenvector, initialVector
        }

        // Interrupt the final descriptor lookup, after traversal, with no later
        // vertex available to trigger another cancellation check.
        private static func run(_ measure: Measure, size: Int, stop: Int?) -> Int {
            let input = Islands(listing: (0 ..< size).map { _ in Vertex() })
            var hashes = 0
            var lateEvents = 0
            for vertex in input.listing {
                vertex.onHash = {
                    hashes += 1
                    if hashes == stop { withUnsafeCurrentTask { $0?.cancel() } }
                }
            }
            func observe() {
                if Task.isCancelled { lateEvents += 1 }
            }
            try? input.withTaskCancellation { graph in
                let result: CentralityResult<Vertex>
                switch measure {
                    case .degree: result = graph.centrality(using: .degree().observing { _ in observe() })
                    case .closeness: result = graph.centrality(using: .closeness())
                    case .betweenness: result = graph.centrality(using: .betweenness())
                    case .predecessors: result = graph.centrality(using: .betweenness(using: .bfs().recordingAllPredecessors()))
                    case .eigenvector: result = graph.centrality(using: .eigenvector(maxIterations: 1))
                    case .initialVector: result = graph.centrality(using: .eigenvector(maxIterations: 0))
                }
                if let stop {
                    #expect(hashes == stop)
                    #expect(Task.isCancelled)
                    #expect(!result.isComplete)
                    #expect(result.values.isEmpty && result.normalizedValues.isEmpty)
                    #expect(lateEvents == 0)
                } else {
                    #expect(result.isComplete && result.values.count == size)
                }
            }
            return hashes
        }

        @Test(arguments: [false, true])
        func interruptedSnapshotStopsAtTheFirstHash(pageRank: Bool) async {
            await Task {
                let input = Islands(listing: (0 ..< 8).map { _ in Vertex() })
                var hashes = 0
                var lateEvents = 0
                func interruptSnapshot() {
                    for vertex in input.listing {
                        vertex.onHash = {
                            hashes += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                        }
                    }
                }
                try? input.withTaskCancellation { graph in
                    let result: CentralityResult<Vertex>
                    if pageRank {
                        result = graph.centrality(
                            using: .pageRank(maxIterations: 1).observing { event in
                                if case .iterationStarted = event { interruptSnapshot() } else { lateEvents += 1 }
                            }
                        )
                    } else {
                        result = graph.centrality(
                            using: .eigenvector(maxIterations: 1).observing { event in
                                if case .iterationStarted = event { interruptSnapshot() } else { lateEvents += 1 }
                            }
                        )
                    }
                    #expect(!result.isComplete && result.values.isEmpty)
                }
                #expect(hashes == 1)
                #expect(lateEvents == 0)
            }.value
        }

        @Test(arguments: Measure.allCases, [1, 4])
        func cancellationDuringTheLastScoreDiscardsTheRanking(_ measure: Measure, size: Int) async throws {
            let count = Self.run(measure, size: size, stop: nil)
            try #require(count > 0)
            await Task { _ = Self.run(measure, size: size, stop: count) }.value
        }
    }
#endif
