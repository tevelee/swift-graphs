import CompilationTesting
import CompletionTesting
import Testing

#if !CORE_COMPLETIONS
    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct BidirectionalSearchTests {
        @Test func suggestForwardSearchAndIndexing() async {
            await assertCompilation {
                """
                import Graphs
                func route<G: IncidenceGraph>(_ g: G) where G.VertexDescriptor == Int {
                    _ = g.shortestPath(from: 0, to: 1, using: .bidirectionalBFS())
                    _ = g.shortestPath(from: 0, to: 1, using: .bidirectionalDijkstra(weight: .unit))
                    _ = g.shortestPath(from: 0, to: 1, using: .bidirectionalDijkstra())
                }
                """
            } diagnostics: {
                """
                import Graphs
                func route<G: IncidenceGraph>(_ g: G) where G.VertexDescriptor == Int {
                    _ = g.shortestPath(from: 0, to: 1, using: .bidirectionalBFS())
                                                               ˄
                                                               ╰─ error: 'bidirectionalBFS()' is unavailable: \
                Use '.bfs()' for outgoing edges only. \
                With a vertex list, call 'indexingIncomingEdges()' to search from both ends.
                    _ = g.shortestPath(from: 0, to: 1, using: .bidirectionalDijkstra(weight: .unit))
                                                               ˄
                                                               ╰─ error: 'bidirectionalDijkstra(weight:)' is unavailable: \
                Use '.dijkstra(weight:)' for outgoing edges only. \
                With a vertex list, call 'indexingIncomingEdges()' to search from both ends.
                    _ = g.shortestPath(from: 0, to: 1, using: .bidirectionalDijkstra())
                                                               ˄
                                                               ╰─ error: 'bidirectionalDijkstra()' is unavailable: \
                Supply nonnegative costs with '.bidirectionalDijkstra(weight:)'. \
                For outgoing edges only, use '.dijkstra(weight:)'.
                }
                """
            }

            await assertCompilation {
                """
                import Graphs
                func route<G: IncidenceGraph>(_ g: G) where G.VertexDescriptor == Int {
                    _ = g.shortestPath(from: 0, to: 1, using: .bfs())
                    _ = g.shortestPath(from: 0, to: 1, using: .dijkstra(weight: .unit))
                }
                func roundTrip<G: IncidenceGraph & VertexListGraph>(_ g: G) where G.VertexDescriptor == Int {
                    let indexed = g.memoized().indexingIncomingEdges()
                    _ = indexed.shortestPath(from: 0, to: 1, using: .bidirectionalBFS())
                    _ = indexed.shortestPath(from: 1, to: 0, using: .bidirectionalDijkstra(weight: .unit))
                }
                """
            } diagnostics: {
                ""
            }
        }

        @Test func keepOneSuggestionPerFactory() throws {
            let client = """
                import Graphs
                func route(_ g: WeightedGraph<Int, UInt>) {
                    _ = g.shortestPath(from: 0, to: 1, using: .1️⃣)
                }
                """
            let choices = try completions(in: client).filter { $0.baseName.hasPrefix("bidirectional") }
            #expect(choices.map(\.name).sorted() == ["bidirectionalBFS()", "bidirectionalDijkstra()", "bidirectionalDijkstra(weight:)"])
        }
    }
#endif
