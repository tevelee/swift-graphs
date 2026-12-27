import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct TraitDiagnosticTests {
    @Test func bestFirstTraversal() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.traverse(from: 0, using: .bestFirst(heuristic: .uniform(0)).observing(.vertexExamined) { _ in })
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.traverse(from: 0, using: .bestFirst(heuristic: .uniform(0)).observing(.vertexExamined) { _ in })
                                                        ˄
                                                        ╰─ error: 'bestFirst(heuristic:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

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

    @Test func weightedTraversals() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 2)])
                _ = graph.traverse(from: 0, using: .dijkstra().traversal(edges: .relaxed))
                _ = graph.traverse(from: 0, using: .uniformCostSearch(weight: .value).traversal())
                _ = graph.traverse(from: 0, using: .aStar(heuristic: .uniform(UInt(0))).excluding([1]).traversal())
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 2)])
                    _ = graph.traverse(from: 0, using: .dijkstra().traversal(edges: .relaxed))
                                                        ˄
                                                        ╰─ error: 'dijkstra()' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.traverse(from: 0, using: .uniformCostSearch(weight: .value).traversal())
                                                        ˄
                                                        ╰─ error: 'uniformCostSearch(weight:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.traverse(from: 0, using: .aStar(heuristic: .uniform(UInt(0))).excluding([1]).traversal())
                                                        ˄
                                                        ╰─ error: 'aStar(heuristic:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func colorMap() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                var colors = IndexedPropertyMap(count: 2, repeating: Int?.none)
                _ = graph.coloring(storingIn: &colors)
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    var colors = IndexedPropertyMap(count: 2, repeating: Int?.none)
                    _ = graph.coloring(storingIn: &colors)
                              ˄
                              ╰─ error: 'coloring(storingIn:)' is unavailable: \
                Enable the "Analysis" trait of swift-graphs in Package.swift.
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

    @Test func generation() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = AdjacencyList.randomGraph(vertexCount: 4, using: .barabasiAlbert(edgesPerVertex: 2))
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    _ = AdjacencyList.randomGraph(vertexCount: 4, using: .barabasiAlbert(edgesPerVertex: 2))
                                                                          ˄
                                                                          ╰─ error: 'barabasiAlbert(edgesPerVertex:)' is unavailable: \
                Enable the "Generation" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func routing() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.shortestPath(from: 0, to: 1, using: .timeDependentDijkstra(departingAt: 0) { _, time in time + 1 })
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.shortestPath(from: 0, to: 1, using: .timeDependentDijkstra(departingAt: 0) { _, time in time + 1 })
                                                                   ˄
                                                                   ╰─ error: 'timeDependentDijkstra(departingAt:arrival:)' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func serialization() async {
        await assertCompilation {
            """
            import Graphs
            import Foundation
            func run(_ graph: AdjacencyList) throws {
                let formatter = GraphFormatter()
                let data: Data = try formatter.format(graph, using: .json())
                var copy = AdjacencyList()
                try formatter.read(data, using: .json(), into: &copy)
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                import Foundation
                func run(_ graph: AdjacencyList) throws {
                    let formatter = GraphFormatter()
                                    ˄
                                    ╰─ error: 'GraphFormatter' is unavailable: Enable the "Serialization" trait of swift-graphs in Package.swift.
                    let data: Data = try formatter.format(graph, using: .json())
                    var copy = AdjacencyList()
                    try formatter.read(data, using: .json(), into: &copy)
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func gridGraph() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = GridGraph.cells(in: ["..#", "#.."]) { $0 == "." }
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    _ = GridGraph.cells(in: ["..#", "#.."]) { $0 == "." }
                        ˄
                        ╰─ error: 'GridGraph' is unavailable: Enable the "GridGraph" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func bipartiteGraph() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = BipartiteAdjacencyList()
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    _ = BipartiteAdjacencyList()
                        ˄
                        ╰─ error: 'BipartiteAdjacencyList' is unavailable: Enable the "BipartiteGraph" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func graphFamilies() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = CompleteGraph(vertices: ["Rome", "Paris"])
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    _ = CompleteGraph(vertices: ["Rome", "Paris"])
                        ˄
                        ╰─ error: 'CompleteGraph' is unavailable: Enable the "GraphFamilies" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }
}
