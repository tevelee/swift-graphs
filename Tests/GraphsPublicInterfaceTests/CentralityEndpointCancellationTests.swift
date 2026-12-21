#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct CentralityEndpointCancellationTests {
        private final class Vertex: Hashable {
            var readsAfterCancellation = 0

            static func == (lhs: Vertex, rhs: Vertex) -> Bool {
                if Task.isCancelled { lhs.readsAfterCancellation += 1 }
                return lhs === rhs
            }

            func hash(into hasher: inout Hasher) {
                if Task.isCancelled { readsAfterCancellation += 1 }
                hasher.combine(ObjectIdentifier(self))
            }
        }

        private struct Pair: BidirectionalGraph, VertexListGraph {
            let a = Vertex()
            let b = Vertex()

            var vertexCount: Int { 2 }
            func vertices() -> [Vertex] { [a, b] }
            func outgoingEdges(of vertex: Vertex) -> [Vertex] { [vertex] }
            func outDegree(of vertex: Vertex) -> Int { 1 }
            func incomingEdges(of vertex: Vertex) -> [Vertex] { [vertex === a ? b : a] }
            func inDegree(of vertex: Vertex) -> Int { 1 }
            func source(of edge: Vertex) -> Vertex? {
                withUnsafeCurrentTask { $0?.cancel() }
                return edge
            }
            func destination(of edge: Vertex) -> Vertex? {
                withUnsafeCurrentTask { $0?.cancel() }
                return edge === a ? b : a
            }
        }

        enum Measure: CaseIterable {
            case pageRank, eigenvector
        }

        @Test(arguments: Measure.allCases, [false, true])
        func cancelledEndpointSkipsIndexLookup(measure: Measure, weighted: Bool) async {
            await Task {
                let pair = Pair()
                var strengths = 0
                #expect(throws: CancellationError.self) {
                    try pair.withTaskCancellation { graph in
                        typealias View = CancellableGraphView<Pair>
                        let strength = CostDefinition<View, Double>.edge { _ in
                            strengths += 1
                            return 1
                        }
                        switch measure {
                            case .pageRank:
                                let strategy = PageRankCentralityAlgorithm<View>()
                                _ = graph.centrality(using: weighted ? strategy.weighted(by: strength) : strategy)
                            case .eigenvector:
                                let strategy = EigenvectorCentralityAlgorithm<View>()
                                _ = graph.centrality(using: weighted ? strategy.weighted(by: strength) : strategy)
                        }
                    }
                }
                #expect(pair.a.readsAfterCancellation + pair.b.readsAfterCancellation == 0)
                #expect(strengths == 0)
            }.value
        }
    }
#endif
