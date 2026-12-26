import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct TraitDiagnosticTests {
    @Test func connectivity() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
                _ = graph.shortestPath(from: 0, to: 1, using: .dag(weight: .value))
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
                    _ = graph.shortestPath(from: 0, to: 1, using: .dag(weight: .value))
                                                                   ˄
                                                                   ╰─ error: 'dag(weight:)' is unavailable: \
                Enable the "Connectivity" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func derivedGraphs() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.cartesianProduct(with: graph).edges()
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.cartesianProduct(with: graph).edges()
                              ˄
                              ╰─ error: 'cartesianProduct(with:)' is unavailable: Enable the "DerivedGraphs" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func planarity() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.planarDrawing()
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.planarDrawing()
                              ˄
                              ╰─ error: 'planarDrawing()' is unavailable: Enable the "Planarity" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func specializedStorage() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = AdjacencyList.CSR()
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    _ = AdjacencyList.CSR()
                                      ˄
                                      ╰─ error: 'CSR' is unavailable: Enable the "SpecializedStorage" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func analysis() async {
        await assertCompilation {
            """
            import Graphs
            typealias Network = InlineGraph<Int, SimpleEdge<Int>>
            func run(_ graph: Network, using algorithm: some CentralityAlgorithm<Network>) {
                _ = graph.centrality(using: algorithm)
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                typealias Network = InlineGraph<Int, SimpleEdge<Int>>
                func run(_ graph: Network, using algorithm: some CentralityAlgorithm<Network>) {
                    _ = graph.centrality(using: algorithm)
                              ˄
                              ╰─ error: 'centrality(using:)' is unavailable: Enable the "Analysis" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func advanced() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.cliques()
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.cliques()
                              ˄
                              ╰─ error: 'cliques()' is unavailable: Enable the "Advanced" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func optimization() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.maximumMatching()
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.maximumMatching()
                              ˄
                              ╰─ error: 'maximumMatching()' is unavailable: Enable the "Optimization" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }
}
