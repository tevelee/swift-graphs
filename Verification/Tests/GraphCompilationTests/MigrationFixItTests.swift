import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct MigrationFixItTests {
    @Test func algorithmResults() async {
        await assertCompilation {
            """
            import Graphs
            func results(_ coloring: GraphColoring<Int, Int>, _ cliques: CliqueDetectionResult<Int>, _ flow: MaximumFlowResult<Int, Int, Int>) {
                _ = coloring.chromaticNumber
                _ = cliques.maximalCliqueSize
                _ = flow.minCutEdges
                _ = flow.isMinCutEdge(0)
            }
            """
        } diagnostics: {
            """
            import Graphs
            func results(_ coloring: GraphColoring<Int, Int>, _ cliques: CliqueDetectionResult<Int>, _ flow: MaximumFlowResult<Int, Int, Int>) {
                _ = coloring.chromaticNumber
                             ˄
                             ╰─ error: 'chromaticNumber' has been renamed to 'colorCount': This counts the colors used by this coloring.
                             ╰─ fix-it: colorCount
                _ = cliques.maximalCliqueSize
                            ˄
                            ╰─ error: 'maximalCliqueSize' has been renamed to 'maximumCliqueSize'
                            ╰─ fix-it: maximumCliqueSize
                _ = flow.minCutEdges
                         ˄
                         ╰─ error: 'minCutEdges' has been renamed to 'cutEdges'
                         ╰─ fix-it: cutEdges
                _ = flow.isMinCutEdge(0)
                         ˄
                         ╰─ error: 'isMinCutEdge' has been renamed to 'isCutEdge(_:)'
                         ╰─ fix-it: isCutEdge
            }
            """
        }
        await assertCompilation {
            """
            import Graphs
            func results(_ coloring: GraphColoring<Int, Int>, _ cliques: CliqueDetectionResult<Int>, _ flow: MaximumFlowResult<Int, Int, Int>) {
                _ = coloring.colorCount
                _ = cliques.maximumCliqueSize
                _ = flow.cutEdges
                _ = flow.isCutEdge(0)
            }
            """
        } diagnostics: {
            ""
        }
    }

    @Test func edgeStorage() async {
        await assertCompilation {
            """
            import Graphs
            let storage = OrderedEdgeStorage<Int>().cacheInOutEdges()
            """
        } diagnostics: {
            """
            import Graphs
            let storage = OrderedEdgeStorage<Int>().cacheInOutEdges()
                                                    ˄
                                                    ╰─ error: 'cacheInOutEdges()' has been renamed to 'indexed()'
                                                    ╰─ fix-it: indexed
            """
        }
        await assertCompilation {
            """
            import Graphs
            let storage = OrderedEdgeStorage<Int>().indexed()
            """
        } diagnostics: {
            ""
        }
    }

    #if FULL_COMPLETIONS
        @Test func coloring() async {
            await assertCompilation {
                """
                import Graphs
                func queries(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.colorGraph()
                    _ = graph.colorGraph(using: .greedy())
                    var colors = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
                    _ = graph.colorGraph(storingIn: &colors, using: .greedy())
                }
                """
            } diagnostics: {
                """
                import Graphs
                func queries(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.colorGraph()
                              ˄
                              ╰─ error: 'colorGraph()' has been renamed to 'coloring()'
                              ╰─ fix-it: coloring
                    _ = graph.colorGraph(using: .greedy())
                              ˄
                              ╰─ error: 'colorGraph(using:)' has been renamed to 'coloring(using:)'
                              ╰─ fix-it: coloring
                    var colors = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
                    _ = graph.colorGraph(storingIn: &colors, using: .greedy())
                              ˄
                              ╰─ error: 'colorGraph(storingIn:using:)' has been renamed to 'coloring(storingIn:using:)'
                              ╰─ fix-it: coloring
                }
                """
            }
            await assertCompilation {
                """
                import Graphs
                func queries(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.coloring()
                    _ = graph.coloring(using: .greedy())
                    var colors = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
                    _ = graph.coloring(storingIn: &colors, using: .greedy())
                }
                """
            } diagnostics: {
                ""
            }
        }

        @Test func cliquesCommunitiesAndVertexOrder() async {
            await assertCompilation {
                """
                import Graphs
                func queries(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.findCliques()
                    _ = graph.findCliques(using: .bronKerbosch())
                    _ = graph.detectCommunities()
                    _ = graph.detectCommunities(using: .louvain())
                    _ = graph.orderVertices()
                    _ = graph.orderVertices(using: .smallestLastVertex())
                }
                """
            } diagnostics: {
                """
                import Graphs
                func queries(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.findCliques()
                              ˄
                              ╰─ error: 'findCliques()' has been renamed to 'cliques()'
                              ╰─ fix-it: cliques
                    _ = graph.findCliques(using: .bronKerbosch())
                              ˄
                              ╰─ error: 'findCliques(using:)' has been renamed to 'cliques(using:)'
                              ╰─ fix-it: cliques
                    _ = graph.detectCommunities()
                              ˄
                              ╰─ error: 'detectCommunities()' has been renamed to 'communities()'
                              ╰─ fix-it: communities
                    _ = graph.detectCommunities(using: .louvain())
                              ˄
                              ╰─ error: 'detectCommunities(using:)' has been renamed to 'communities(using:)'
                              ╰─ fix-it: communities
                    _ = graph.orderVertices()
                              ˄
                              ╰─ error: 'orderVertices()' has been renamed to 'vertexOrder()'
                              ╰─ fix-it: vertexOrder
                    _ = graph.orderVertices(using: .smallestLastVertex())
                              ˄
                              ╰─ error: 'orderVertices(using:)' has been renamed to 'vertexOrder(using:)'
                              ╰─ fix-it: vertexOrder
                }
                """
            }
            await assertCompilation {
                """
                import Graphs
                func queries(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.cliques()
                    _ = graph.cliques(using: .bronKerbosch())
                    _ = graph.communities()
                    _ = graph.communities(using: .louvain())
                    _ = graph.vertexOrder()
                    _ = graph.vertexOrder(using: .smallestLastVertex())
                }
                """
            } diagnostics: {
                ""
            }
        }

        @Test func starHub() async {
            await assertCompilation {
                """
                import Graphs
                let hub = StarGraph(leafCount: 2).center
                """
            } diagnostics: {
                """
                import Graphs
                let hub = StarGraph(leafCount: 2).center
                                                  ˄
                                                  ╰─ error: 'center' has been renamed to 'hub'
                                                  ╰─ fix-it: hub
                """
            }
            await assertCompilation {
                """
                import Graphs
                let hub = StarGraph(leafCount: 2).hub
                """
            } diagnostics: {
                ""
            }
        }
    #endif
}
