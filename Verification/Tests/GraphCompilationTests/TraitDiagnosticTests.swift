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

    @Test func bidirectionalLabelsDoNotRequireHashableVertices() async {
        await assertCompilation {
            """
            import Graphs
            func label<G: BidirectionalGraph & VertexListGraph>(
                _ query: ComponentQueries<G>, into labels: inout some MutablePropertyMap<G.VertexDescriptor, Int?>
            ) {
                _ = query.weak(storingLabelsIn: &labels)
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func label<G: BidirectionalGraph & VertexListGraph>(
                    _ query: ComponentQueries<G>, into labels: inout some MutablePropertyMap<G.VertexDescriptor, Int?>
                ) {
                    _ = query.weak(storingLabelsIn: &labels)
                              ˄
                              ╰─ error: 'weak(storingLabelsIn:)' is unavailable: \
                Enable the "Connectivity" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func componentLabelsAndHierarchyQueries() async {
        await assertCompilation {
            """
            import Graphs
            func run(_ graph: AdjacencyList) {
                var labels = DictionaryPropertyMap<AdjacencyList.VertexDescriptor, Int?>(defaultValue: nil)
                _ = graph.components.weak(storingLabelsIn: &labels)
                _ = graph.contractionHierarchy(weight: .unit)
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run(_ graph: AdjacencyList) {
                    var labels = DictionaryPropertyMap<AdjacencyList.VertexDescriptor, Int?>(defaultValue: nil)
                    _ = graph.components.weak(storingLabelsIn: &labels)
                                         ˄
                                         ╰─ error: 'weak(storingLabelsIn:)' is unavailable: \
                Enable the "Connectivity" trait of swift-graphs in Package.swift.
                    _ = graph.contractionHierarchy(weight: .unit)
                              ˄
                              ╰─ error: 'contractionHierarchy(weight:vertexRank:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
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
                _ = graph.products(with: graph).cartesian().edges()
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.products(with: graph).cartesian().edges()
                              ˄
                              ╰─ error: 'products(with:)' is unavailable: Enable the "DerivedGraphs" trait of swift-graphs in Package.swift.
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

    @Test func distanceMetrics() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.distanceMetrics.radius(using: .bfs())
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.distanceMetrics.radius(using: .bfs())
                              ˄
                              ╰─ error: 'distanceMetrics' is unavailable: \
                Enable the "Analysis" trait of swift-graphs in Package.swift.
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

    @Test func hamiltonianEndpoints() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.hamiltonian.path(from: 0, to: 1)
            }
            """
        } diagnostics: {
            #if !TOURS_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.hamiltonian.path(from: 0, to: 1)
                              ˄
                              ╰─ error: 'hamiltonian' is unavailable: Enable the "Tours" trait of swift-graphs in Package.swift.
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

    @Test func binaryStorageKeepsChildPositions() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                var tree = AdjacencyListWithEdges(edgeStorage: BinaryEdgeStore())
                let root = tree.addVertex()
                let child = tree.addVertex()
                tree.setRightNeighbor(of: root, to: child)
                _ = tree.leftNeighbor(of: root)
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    var tree = AdjacencyListWithEdges(edgeStorage: BinaryEdgeStore())
                                                                   ˄
                                                                   ╰─ error: 'BinaryEdgeStore' is unavailable: \
                Enable the "SpecializedStorage" trait of swift-graphs in Package.swift.
                    let root = tree.addVertex()
                    let child = tree.addVertex()
                    tree.setRightNeighbor(of: root, to: child)
                    _ = tree.leftNeighbor(of: root)
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func pathEnumeration() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.allPaths(from: 0, to: 1, using: .dfs(maxLength: 2).allowingTraversal { $0.depth < 2 })
                _ = graph.allShortestPaths(from: 0, until: { $0 == 1 }, weight: .unit)
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.allPaths(from: 0, to: 1, using: .dfs(maxLength: 2).allowingTraversal { $0.depth < 2 })
                                                               ˄
                                                               ╰─ error: 'dfs(maxLength:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.allShortestPaths(from: 0, until: { $0 == 1 }, weight: .unit)
                              ˄
                              ╰─ error: 'allShortestPaths(from:until:weight:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func observedMinimumCostFlow() async {
        await assertCompilation {
            """
            import Graphs
            func ship(_ network: WeightedGraph<Int, Int>) {
                _ = network.flow(from: 0, to: 1).minimumCost(
                    demand: 2,
                    using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .value)
                        .observing(.cases().flowUpdated) { _ = $0.flow }
                        .observing(.cases().iterationCompleted) { _ = $0.totalCost }
                )
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func ship(_ network: WeightedGraph<Int, Int>) {
                    _ = network.flow(from: 0, to: 1).minimumCost(
                                ˄
                                ╰─ error: 'flow(from:to:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                        demand: 2,
                        using: .successiveShortestPaths(capacity: .uniform(1), unitCost: .value)
                                ˄
                                ╰─ error: 'successiveShortestPaths(capacity:unitCost:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                            .observing(.cases().flowUpdated) { _ = $0.flow }
                            .observing(.cases().iterationCompleted) { _ = $0.totalCost }
                    )
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func observedMaximumFlow() async {
        await assertCompilation {
            """
            import Graphs
            func solve(_ network: WeightedGraph<Int, Int>) {
                var flows = DictionaryPropertyMap<KeyedEdge<Int>, Int>(defaultValue: 0)
                _ = network.flow(from: 0, to: 1).maximum(
                    storingEdgeFlowsIn: &flows,
                    using: .dinic().observing(.cases().levelAssigned) { _ = $0.level }
                )
                _ = network.flow(from: 0, to: 1).maximum(
                    using: .edmondsKarp(capacity: .value).observing(.edgeExamined) { _ = $0.residualCapacity }
                )
                _ = network.flow(from: 0, to: 1).maximum(
                    using: .fordFulkerson().augmentingPaths(using: .dfs()).observing(.cases().flowUpdated) { _ = $0.flow }
                )
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func solve(_ network: WeightedGraph<Int, Int>) {
                    var flows = DictionaryPropertyMap<KeyedEdge<Int>, Int>(defaultValue: 0)
                    _ = network.flow(from: 0, to: 1).maximum(
                                ˄
                                ╰─ error: 'flow(from:to:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                        storingEdgeFlowsIn: &flows,
                        using: .dinic().observing(.cases().levelAssigned) { _ = $0.level }
                                ˄
                                ╰─ error: 'dinic()' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                    )
                    _ = network.flow(from: 0, to: 1).maximum(
                                ˄
                                ╰─ error: 'flow(from:to:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                        using: .edmondsKarp(capacity: .value).observing(.edgeExamined) { _ = $0.residualCapacity }
                                ˄
                                ╰─ error: 'edmondsKarp(capacity:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                    )
                    _ = network.flow(from: 0, to: 1).maximum(
                                ˄
                                ╰─ error: 'flow(from:to:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                        using: .fordFulkerson().augmentingPaths(using: .dfs()).observing(.cases().flowUpdated) { _ = $0.flow }
                                ˄
                                ╰─ error: 'fordFulkerson()' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                    )
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func flowMapAndMatchingObjective() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                var flows = DictionaryPropertyMap<SimpleEdge<Int>, Int>(defaultValue: 0)
                _ = graph.flow(from: 0, to: 1).maximum(capacity: .uniform(1), storingEdgeFlowsIn: &flows)
                guard let view = graph.bipartiteView() else { return }
                _ = view.maximumMatching(
                    using: .hungarian(minimizing: .uniform(1)).observing(.vertexExamined) { _ in }
                )
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    var flows = DictionaryPropertyMap<SimpleEdge<Int>, Int>(defaultValue: 0)
                    _ = graph.flow(from: 0, to: 1).maximum(capacity: .uniform(1), storingEdgeFlowsIn: &flows)
                              ˄
                              ╰─ error: 'flow(from:to:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                    guard let view = graph.bipartiteView() else { return }
                    _ = view.maximumMatching(
                             ˄
                             ╰─ error: 'maximumMatching(using:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                        using: .hungarian(minimizing: .uniform(1)).observing(.vertexExamined) { _ in }
                                ˄
                                ╰─ error: 'hungarian(minimizing:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                    )
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func observedMatching() async {
        await assertCompilation {
            """
            import Graphs
            func match(_ offers: InlineGraph<Int, SimpleEdge<Int>>) {
                _ = offers.maximumMatching(
                    using: .blossom().observing(.cases().matchingAugmented) { _ in }
                )
            }
            func assign<G: BipartiteGraph & IncidenceGraph>(_ jobs: G) {
                var partners = DictionaryPropertyMap<G.VertexDescriptor, G.VertexDescriptor?>(defaultValue: nil)
                _ = jobs.maximumMatching(
                    storingPartnersIn: &partners,
                    using: .hopcroftKarp().observing(.cases().matchingUpdated) { _ = $0.source }
                )
                _ = jobs.maximumMatching(
                    using: .hungarian(maximizing: .uniform(1)).observing(.cases().alternatingPathFound) { _ in }
                )
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func match(_ offers: InlineGraph<Int, SimpleEdge<Int>>) {
                    _ = offers.maximumMatching(
                               ˄
                               ╰─ error: 'maximumMatching(using:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                        using: .blossom().observing(.cases().matchingAugmented) { _ in }
                                ˄
                                ╰─ error: 'blossom()' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                    )
                }
                func assign<G: BipartiteGraph & IncidenceGraph>(_ jobs: G) {
                    var partners = DictionaryPropertyMap<G.VertexDescriptor, G.VertexDescriptor?>(defaultValue: nil)
                    _ = jobs.maximumMatching(
                             ˄
                             ╰─ error: 'maximumMatching(storingPartnersIn:using:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                        storingPartnersIn: &partners,
                        using: .hopcroftKarp().observing(.cases().matchingUpdated) { _ = $0.source }
                                ˄
                                ╰─ error: 'hopcroftKarp()' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                    )
                    _ = jobs.maximumMatching(
                             ˄
                             ╰─ error: 'maximumMatching(using:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                        using: .hungarian(maximizing: .uniform(1)).observing(.cases().alternatingPathFound) { _ in }
                                ˄
                                ╰─ error: 'hungarian(maximizing:)' is unavailable: \
                Enable the "Optimization" trait of swift-graphs in Package.swift.
                    )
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

    @Test func cliques() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.cliques()
            }
            """
        } diagnostics: {
            #if !CLIQUES_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.cliques()
                              ˄
                              ╰─ error: 'cliques()' is unavailable: Enable the "Cliques" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func isomorphism() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                let graph = InlineGraph(edges: [(0, 1)])
                _ = graph.isIsomorphic(to: graph)
            }
            """
        } diagnostics: {
            #if !ISOMORPHISM_COMPLETIONS
                """
                import Graphs
                func run() {
                    let graph = InlineGraph(edges: [(0, 1)])
                    _ = graph.isIsomorphic(to: graph)
                              ˄
                              ╰─ error: 'isIsomorphic(to:)' is unavailable: Enable the "Isomorphism" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func customCliqueStream() async {
        await assertCompilation {
            """
            import Graphs
            typealias Network = InlineGraph<Int, SimpleEdge<Int>>
            func run(_ graph: Network, using strategy: some MaximalCliqueSequenceAlgorithm<Network>) {
                _ = strategy.maximalCliques(in: graph)
                _ = strategy.cliques(in: graph)
                _ = graph.maximalCliques(using: strategy)
            }
            """
        } diagnostics: {
            #if !CLIQUES_COMPLETIONS
                """
                import Graphs
                typealias Network = InlineGraph<Int, SimpleEdge<Int>>
                func run(_ graph: Network, using strategy: some MaximalCliqueSequenceAlgorithm<Network>) {
                    _ = strategy.maximalCliques(in: graph)
                    _ = strategy.cliques(in: graph)
                    _ = graph.maximalCliques(using: strategy)
                              ˄
                              ╰─ error: 'maximalCliques(using:)' is unavailable: Enable the "Cliques" trait of swift-graphs in Package.swift.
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
                var partners = IndexedPropertyMap(count: 2, repeating: Int?.none)
                _ = graph.maximumMatching(storingPartnersIn: &partners)
                guard let shifts = graph.bipartiteView() else { return }
                _ = shifts.maximumMatching(storingPartnersIn: &partners)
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
                    var partners = IndexedPropertyMap(count: 2, repeating: Int?.none)
                    _ = graph.maximumMatching(storingPartnersIn: &partners)
                              ˄
                              ╰─ error: 'maximumMatching(storingPartnersIn:)' is unavailable: Enable the "Optimization" trait of swift-graphs in Package.swift.
                    guard let shifts = graph.bipartiteView() else { return }
                    _ = shifts.maximumMatching(storingPartnersIn: &partners)
                               ˄
                               ╰─ error: 'maximumMatching(storingPartnersIn:)' is unavailable: Enable the "Optimization" trait of swift-graphs in Package.swift.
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

    @Test func independentEdges() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = AdjacencyList.randomGraph(vertexCount: 4, using: .independentEdges { _, _ in 1 })
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    _ = AdjacencyList.randomGraph(vertexCount: 4, using: .independentEdges { _, _ in 1 })
                                                                          ˄
                                                                          ╰─ error: 'independentEdges' is unavailable: \
                Enable the "Generation" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func observedUniformEdges() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = AdjacencyList.randomGraph(vertexCount: 4, using: .erdosRenyi(edgeProbability: 0.5).observing { if case .edgeSkipped = $0 {} })
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    _ = AdjacencyList.randomGraph(vertexCount: 4, using: .erdosRenyi(edgeProbability: 0.5).observing { if case .edgeSkipped = $0 {} })
                                                                          ˄
                                                                          ╰─ error: 'erdosRenyi(edgeProbability:)' is unavailable: \
                Enable the "Generation" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func observedIndependentEdges() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = AdjacencyList.randomGraph(vertexCount: 4, using: .independentEdges { _, _ in 1 }.observing(.cases().edgeAdded) { _ in })
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    _ = AdjacencyList.randomGraph(vertexCount: 4, using: .independentEdges { _, _ in 1 }.observing(.cases().edgeAdded) { _ in })
                                                                          ˄
                                                                          ╰─ error: 'independentEdges' is unavailable: \
                Enable the "Generation" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func observedRing() async {
        await assertCompilation {
            """
            import Graphs
            func run() {
                _ = AdjacencyList.randomGraph(vertexCount: 4, using: .wattsStrogatz(averageDegree: 2, rewiringProbability: 0).observing(.cases().ringEdgeCreated) { _ in })
            }
            """
        } diagnostics: {
            #if !FULL_COMPLETIONS
                """
                import Graphs
                func run() {
                    _ = AdjacencyList.randomGraph(vertexCount: 4, using: .wattsStrogatz(averageDegree: 2, rewiringProbability: 0).observing(.cases().ringEdgeCreated) { _ in })
                                                                          ˄
                                                                          ╰─ error: 'wattsStrogatz(averageDegree:rewiringProbability:)' is unavailable: \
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
