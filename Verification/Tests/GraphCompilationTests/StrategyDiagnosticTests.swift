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
                          ╰─ error: instance method 'shortestPath(from:using:)' requires that 'BreadthFirstSearch<G>' conform to 'HasSearchGoal'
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
                          ╰─ error: instance method 'allShortestPaths(from:to:using:)' \
            requires that 'BreadthFirstSearch<G>' conform to 'AllShortestPathsAlgorithm'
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

    #if !CORE_COMPLETIONS
        @Test func repeatSingleSourceSearchForAllPairs() async {
            await assertCompilation {
                """
                import Graphs
                func run<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor == Int {
                    let search = Dijkstra<G, UInt>(weight: .unit)
                    _ = graph.shortestPathsForAllPairs(using: search.allPairs())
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
                              ╰─ error: instance method 'shortestPathsForAllPairs(using:)' \
                requires that 'Dijkstra<G, UInt>' conform to 'ShortestPathsForAllPairsAlgorithm'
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
                    _ = graph.traverse(from: 0, using: search.traversal(edges: .examined))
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
                              ╰─ error: instance method 'traverse(from:using:)' requires that 'Dijkstra<G, UInt>' conform to 'TraversalAlgorithm'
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
                              ╰─ error: instance method 'search(fromAnyOf:using:)' \
                requires that 'AStar<G, UInt, UInt, UInt>' conform to 'MultiSourceSearchAlgorithm'
                }
                """
            }
        }
    #endif
}
