import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct RecoveryDiagnosticTests {
    @Test func indexIncomingEdges() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.indexingIncomingEdges().undirected().hasPath(from: 1, to: 0)
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.undirected().hasPath(from: 1, to: 0)
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.undirected().hasPath(from: 1, to: 0)
                          ˄
                          ╰─ error: 'undirected()' is unavailable: This graph lists only outgoing edges. Call 'indexingIncomingEdges()' first.
            }
            """
        }
    }

    #if !CORE_COMPLETIONS
        @Test func signedEdgeValues() async {
            await assertCompilation {
                """
                import Graphs
                func run() {
                    let graph = WeightedGraph<Int, Int> { (0, 1, 2) }
                    _ = graph.shortestDistance(from: 0, to: 1, weight: .nonnegative(.value))
                    let _: Int? = graph.fromAnyOf([0]).shortestDistance(to: 1, weight: .nonnegative(.value))
                    _ = graph.shortestDistance(from: 0, to: 1, using: .bellmanFord(weight: .value))
                }
                """
            } diagnostics: {
                ""
            }

            await assertCompilation {
                """
                import Graphs
                func run() {
                    let graph = WeightedGraph<Int, Int> { (0, 1, 2) }
                    _ = graph.shortestDistance(from: 0, to: 1, weight: .value)
                    let _: Int? = graph.fromAnyOf([0]).shortestDistance(to: 1, weight: .value)
                }
                """
            } diagnostics: {
                """
                import Graphs
                func run() {
                    let graph = WeightedGraph<Int, Int> { (0, 1, 2) }
                    _ = graph.shortestDistance(from: 0, to: 1, weight: .value)
                              ˄
                              ╰─ error: conformance of 'Int' to 'NonnegativeWeight' is unavailable: Weights of this type can be negative. \
                Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights.
                    let _: Int? = graph.fromAnyOf([0]).shortestDistance(to: 1, weight: .value)
                                                       ˄
                                                       ╰─ error: conformance of 'Int' to 'NonnegativeWeight' is unavailable: Weights of this type can be negative. \
                Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights.
                }
                """
            }
        }

        @Test func completeDistanceRow() async {
            await assertCompilation {
                """
                import Graphs
                func run() {
                    let dag = WeightedGraph<Int, UInt8> { (0, 1, 200) }.acyclicView()!
                    let _: [Int: UInt8]? = dag.checkedShortestDistances(from: 0, weight: .value)
                    let _: [Int: UInt8] = dag.shortestDistances(from: 0, using: .dijkstra(weight: .value))
                }
                """
            } diagnostics: {
                ""
            }

            await assertCompilation {
                """
                import Graphs
                func run() {
                    let dag = WeightedGraph<Int, UInt8> { (0, 1, 200) }.acyclicView()!
                    _ = dag.shortestDistances(from: 0, weight: .value)
                }
                """
            } diagnostics: {
                """
                import Graphs
                func run() {
                    let dag = WeightedGraph<Int, UInt8> { (0, 1, 200) }.acyclicView()!
                    _ = dag.shortestDistances(from: 0, weight: .value)
                            ˄
                            ╰─ warning: 'shortestDistances(from:weight:)' is deprecated: \
                Use checkedShortestDistances for a complete row or pass .dijkstra(weight:) explicitly. [#DeprecatedDeclaration]
                }
                """
            }
        }
    #endif
}
