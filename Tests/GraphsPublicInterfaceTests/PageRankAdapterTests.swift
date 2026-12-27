#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct PageRankAdapterTests {
        private final class Pages: IncidenceGraph, VertexListGraph {
            var listings = 0

            func vertices() -> [String] {
                listings += 1
                return listings == 1 ? ["help", "home", "faq"] : []
            }
            func outgoingEdges(of vertex: String) -> [Int] { [] }
            func source(of edge: Int) -> String? { nil }
            func destination(of edge: Int) -> String? { nil }
        }

        // A client strategy implementing only the score writer.
        private struct Rank<G: IncidenceGraph & VertexListGraph>: PageRankAlgorithm where G.VertexDescriptor == String {
            typealias Graph = G
            typealias Event = String
            var finalScore = 0.5

            func centrality(
                in graph: G,
                storingIn scores: inout some MutablePropertyMap<String, Double>,
                observation: AlgorithmObservation<String>?
            ) -> PageRankConvergence {
                for page in graph.vertices() {
                    scores[page] = 0.25
                    observation?.receive(page)
                }
                scores["home"] = finalScore
                return PageRankConvergence(iterations: 1, converged: false)
            }
        }

        @Test func collectsFinalScoresWithoutReopeningVerticesOrRepeatingEvents() {
            let pages = Pages()
            var events: [String] = []
            let rank = Rank<Pages>().observing { events.append($0) }
            let result = pages.centrality(using: rank)
            #expect(pages.listings == 1)
            #expect(events == ["help", "home", "faq"])
            #expect(result.isComplete)
            #expect(result.values == ["home": 0.5, "faq": 0.25, "help": 0.25])
            #expect(result.verticesByCentrality() == ["home", "help", "faq"])
            #expect(result.normalizedCentrality(for: "home") == 1)
        }

        @Test func anUnorderedFinalScoreDiscardsTheRanking() {
            let pages = Pages()
            let result = pages.centrality(using: Rank<Pages>(finalScore: .nan))
            #expect(pages.listings == 1)
            #expect(!result.isComplete && result.values.isEmpty)
            #expect(result.mostCentralVertex() == nil)
        }

        @Test(arguments: [false, true])
        func cancellationDiscardsTheRanking(beforeRun: Bool) async throws {
            try await Task {
                let pages = Pages()
                let view = try pages.withTaskCancellation { $0 }
                let rank = Rank<CancellableGraphView<Pages>>().observing { _ in
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                if beforeRun { withUnsafeCurrentTask { $0?.cancel() } }
                let result = view.centrality(using: rank)
                #expect(!result.isComplete && result.values.isEmpty)
                #expect(pages.listings == (beforeRun ? 0 : 1))
            }.value
        }
    }
#endif
