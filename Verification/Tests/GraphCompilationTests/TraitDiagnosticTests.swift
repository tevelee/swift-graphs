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

    @Test func incrementalPlanners() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 2)])
                let forward = graph.planner(
                    from: 0, to: 1, using: .lpaStar().observing(.vertexExamined) { _ in }
                )
                forward.moveGoal(to: 0)
                _ = forward.distance()
                let reverse = graph.planner(
                    from: 0, to: 1, using: DStarLite(weight: .value)
                )
                reverse.moveStart(to: 1)
                _ = reverse.path()?.vertices
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 2)])
                    let forward = graph.planner(
                                        ˄
                                        ╰─ error: 'planner(from:to:using:)' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                        from: 0, to: 1, using: .lpaStar().observing(.vertexExamined) { _ in }
                                                ˄
                                                ╰─ error: 'lpaStar(heuristic:)' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                    )
                    forward.moveGoal(to: 0)
                    _ = forward.distance()
                    let reverse = graph.planner(
                                        ˄
                                        ╰─ error: 'planner(from:to:using:)' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                        from: 0, to: 1, using: DStarLite(weight: .value)
                                               ˄
                                               ╰─ error: 'DStarLite' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                    )
                    reverse.moveStart(to: 1)
                    _ = reverse.path()?.vertices
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func routingResults() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 2)])
                _ = graph.landmarks([0], weight: .value).heuristic(to: 1).estimatedCost(0, graph)
                let solutions = graph.pathSolutions(
                    from: 0, to: 1, using: .araStar(heuristic: .uniform(0))
                )
                _ = solutions.observing(.vertexExamined) { _ in }.map { $0.cost }
                let routes = graph.paretoPaths(
                    from: 0, to: 1, using: .multiObjectiveDijkstra(minimizing: .value, .value)
                )
                let _: [[UInt]] = routes.map { $0.costs }
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 2)])
                    _ = graph.landmarks([0], weight: .value).heuristic(to: 1).estimatedCost(0, graph)
                              ˄
                              ╰─ error: 'landmarks(_:weight:)' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                    let solutions = graph.pathSolutions(
                                          ˄
                                          ╰─ error: 'pathSolutions(from:to:using:)' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                        from: 0, to: 1, using: .araStar(heuristic: .uniform(0))
                                                ˄
                                                ╰─ error: 'araStar(heuristic:initialInflation:)' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                    )
                    _ = solutions.observing(.vertexExamined) { _ in }.map { $0.cost }
                    let routes = graph.paretoPaths(
                                       ˄
                                       ╰─ error: 'paretoPaths(from:to:using:)' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                        from: 0, to: 1, using: .multiObjectiveDijkstra(minimizing: .value, .value)
                                                ˄
                                                ╰─ error: 'multiObjectiveDijkstra(minimizing:_:_:)' is unavailable: \
                Enable the "Routing" trait of swift-graphs in Package.swift.
                    )
                    let _: [[UInt]] = routes.map { $0.costs }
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
