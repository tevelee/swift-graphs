import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct StrategyDiagnosticTests {
    @Test func omittingTheDestinationRequiresAGoal() async {
        await assertCompilation {
            """
            import Graphs
            func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                _ = graph.shortestPath(from: 0, using: .bfs().until { $0 == 1 })
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                _ = graph.shortestPath(from: 0, using: .bfs())
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                _ = graph.shortestPath(from: 0, using: .bfs())
                          ˄
                          ╰─ error: 'shortestPath(from:using:)' is unavailable: Specify a destination or set a goal with '.until { ... }' on the strategy.
            }
            """
        }
    }

    @Test func tiedPathsRequireAllPredecessors() async {
        await assertCompilation {
            """
            import Graphs
            func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                let bfs = BreadthFirstSearch<G>()
                _ = graph.allShortestPaths(from: 0, to: 1, using: bfs.recordingAllPredecessors())
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                let bfs = BreadthFirstSearch<G>()
                _ = graph.allShortestPaths(from: 0, to: 1, using: bfs)
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                let bfs = BreadthFirstSearch<G>()
                _ = graph.allShortestPaths(from: 0, to: 1, using: bfs)
                          ˄
                          ╰─ error: 'allShortestPaths(from:to:using:)' is unavailable: \
            Append '.recordingAllPredecessors()' to BFS to keep tied paths. Attach observers afterward.
            }
            """
        }
    }

    @Test func countingPathsRequiresAnEndpointRule() async {
        await assertCompilation {
            """
            import Graphs
            func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                let bfs = BreadthFirstSearch<G>()
                let rule = bfs.allowingTraversal { _, to in to != 2 }
                _ = graph.shortestPathCount(from: 0, to: 1, using: rule)
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                let bfs = BreadthFirstSearch<G>()
                let rule = bfs.allowingTraversal { step in step.to != 2 }
                _ = graph.shortestPathCount(from: 0, to: 1, using: rule)
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                let bfs = BreadthFirstSearch<G>()
                let rule = bfs.allowingTraversal { step in step.to != 2 }
                _ = graph.shortestPathCount(from: 0, to: 1, using: rule)
                          ˄
                          ╰─ error: instance method 'shortestPathCount(from:to:as:using:)' \
            requires that 'ContextualBreadthFirstSearch<G>' conform to 'ShortestPathCountAlgorithm'
            }
            """
        }
    }

    @Test func tiedPathsRequireAnEndpointRule() async {
        await assertCompilation {
            """
            import Graphs
            func run<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor == Int {
                let bfs = BreadthFirstSearch<G>().allowingTraversal { _, to in to != 2 }
                _ = bfs.recordingAllPredecessors()
            }
            """
        } diagnostics: {
            ""
        }

        await assertCompilation {
            """
            import Graphs
            func run<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor == Int {
                let bfs = BreadthFirstSearch<G>().allowingTraversal { step in step.to != 2 }
                _ = bfs.recordingAllPredecessors()
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor == Int {
                let bfs = BreadthFirstSearch<G>().allowingTraversal { step in step.to != 2 }
                _ = bfs.recordingAllPredecessors()
                        ˄
                        ╰─ error: 'recordingAllPredecessors()' is unavailable: \
            To keep tied paths, use an endpoint rule with '.allowingTraversal { from, to in ... }' or filter the graph first.
            }
            """
        }
    }

    #if !CORE_COMPLETIONS
        @Test func repeatSingleSourceSearchForAllPairs() async {
            await assertCompilation {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    let search = Dijkstra<G, UInt>(weight: .unit)
                    _ = graph.shortestPathsForAllPairs(repeating: search)
                }
                """
            } diagnostics: {
                ""
            }

            await assertCompilation {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    let search = Dijkstra<G, UInt>(weight: .unit)
                    _ = graph.shortestPathsForAllPairs(using: search)
                }
                """
            } diagnostics: {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    let search = Dijkstra<G, UInt>(weight: .unit)
                    _ = graph.shortestPathsForAllPairs(using: search)
                              ˄
                              ╰─ error: 'shortestPathsForAllPairs(using:)' is unavailable: Use 'shortestPathsForAllPairs(repeating:)' to run this strategy from each vertex.
                }
                """
            }
        }

        @Test func selectEdgesForTraversal() async {
            await assertCompilation {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    let search = Dijkstra<G, UInt>(weight: .unit)
                    _ = graph.traverse(from: 0, using: search.traversal())
                }
                """
            } diagnostics: {
                ""
            }

            await assertCompilation {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    let search = Dijkstra<G, UInt>(weight: .unit)
                    _ = graph.traverse(from: 0, using: search)
                }
                """
            } diagnostics: {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    let search = Dijkstra<G, UInt>(weight: .unit)
                    _ = graph.traverse(from: 0, using: search)
                              ˄
                              ╰─ error: 'traverse(from:using:)' is unavailable: Append '.traversal()' to collect the vertices and edges examined by this search.
                }
                """
            }
        }

        @Test func aStarRequiresOneSource() async {
            await assertCompilation {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    _ = graph.search(from: 0, using: .aStar(weight: .unit, heuristic: .uniform(UInt.zero)))
                    _ = graph.search(fromAnyOf: [0, 1], using: .dijkstra(weight: .unit))
                }
                """
            } diagnostics: {
                ""
            }

            await assertCompilation {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    _ = graph.search(fromAnyOf: [0, 1], using: .aStar(weight: .unit, heuristic: .uniform(UInt.zero)))
                }
                """
            } diagnostics: {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    _ = graph.search(fromAnyOf: [0, 1], using: .aStar(weight: .unit, heuristic: .uniform(UInt.zero)))
                                                                ˄
                                                                ╰─ error: type 'MultiSourceSearchAlgorithm' has no member 'aStar'
                                                                               ˄
                                                                               ╰─ error: cannot infer contextual base in reference to member 'unit'
                                                                                                 ˄
                                                                                                 ╰─ error: cannot infer contextual base in reference to member 'uniform'
                }
                """
            }
        }
    #endif
}
