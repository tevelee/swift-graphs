import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct LazyGraphQueryTests {
    @Test func graphsCanStillUseSequenceLazy() async {
        await assertCompilation {
            """
            import Graphs
            func read<G: IncidenceGraph & Sequence>(_ graph: G, at vertex: G.VertexDescriptor)
            where G.VertexDescriptor: Hashable {
                let items = graph.lazy
                _ = items.map { $0 }
                _ = graph.lazy.allShortestPaths(from: vertex, to: vertex)
            }
            """
        } diagnostics: {
            ""
        }
    }

    @Test func lazyQueriesInferStreamingStrategies() async {
        await assertCompilation {
            """
            import Graphs
            func read(_ graph: WeightedGraph<Int, UInt>) {
                _ = graph.lazy.allShortestPaths(from: 0, to: 1, using: .bfs().recordingAllPredecessors())
                _ = graph.lazy.shortestDistancesForAllPairs()
                _ = graph.lazy.shortestPathsForAllPairs()
                _ = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs())
                _ = graph.lazy.shortestPathsForAllPairs(repeating: .bfs())
            }
            """
        } diagnostics: {
            ""
        }
        #if !CORE_COMPLETIONS
            await assertCompilation {
                """
                import Graphs
                func weak<A: ConnectedComponentsAlgorithm & WeakComponentSequenceAlgorithm>(_ strategy: A)
                where A.Graph == WeightedGraph<Int, UInt> {}
                func strong<A: StronglyConnectedComponentsAlgorithm & StrongComponentSequenceAlgorithm>(_ strategy: A)
                where A.Graph == WeightedGraph<Int, UInt> {}
                func read(_ graph: WeightedGraph<Int, UInt>) {
                    weak(.dfs())
                    strong(.tarjan())
                    _ = graph.lazy.allShortestPaths(from: 0, to: 1, using: .dijkstra().recordingAllPredecessors())
                    _ = graph.lazy.connectedComponents(using: .dfs())
                    _ = graph.lazy.stronglyConnectedComponents(using: .tarjan())
                    _ = graph.lazy.shortestPathsForAllPairs(repeating: .dijkstra())
                }
                """
            } diagnostics: {
                ""
            }
        #endif
    }
}
