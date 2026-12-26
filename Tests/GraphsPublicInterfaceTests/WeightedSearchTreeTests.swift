#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct WeightedSearchTreeTests {
        @Test func onlySettledVerticesSurviveTheBudget() throws {
            let roads = WeightedGraph<Int, UInt> {
                (0, 2, 9)
                (0, 1, 1)
                (1, 2, 2)
                (1, 3, 5)
            }
            var examined: [Int] = []
            let partial = try #require(
                roads.searchTree(
                    from: 0,
                    using: .dijkstra(weight: .value).stoppingAfterExpanding(2).observing(.vertexExamined) { examined.append($0) }
                )
            )
            #expect(examined == [0, 1])
            #expect(Array(partial.vertices()) == [0, 1])
            #expect(roads.searchTree(from: 0, using: .dijkstra(weight: .value).stoppingAfterExpanding(0)) == nil)
            let tree = try #require(roads.searchTree(from: 0, using: .uniformCostSearch(weight: .value).withinCost(3)))
            #expect(tree.parent(of: 2) == 1)
            #expect(!tree.contains(vertex: 3))
            #expect(tree.edges().map { roads[$0] } == [1, 2])
        }

        @Test func boundedWeightsKeepTheImprovementThroughAZeroCostCycle() throws {
            let graph = WeightedGraph<Int, Int> {
                (0, 2, 1)
                (0, 1, 0)
                (1, 2, 0)
                (2, 1, 0)
            }
            let dial = try #require(graph.searchTree(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .value)))
            let binary = try #require(graph.searchTree(from: 0, using: .zeroOneBFS(weight: .value)))
            for tree in [dial, binary] {
                #expect(tree.parent(of: 2) == 1)
                #expect(tree.parent(of: 1) == 0)
                #expect(tree.edgeCount == 2)
                #expect(tree.edges().map { graph[$0] } == [0, 0])
            }
        }

        @Test func implicitGraphExpandsOncePerSettledVertexAndPreservesPolicies() throws {
            var expanded: [Int] = []
            let numbers = LazyIncidenceGraph { (v: Int) in
                expanded.append(v)
                return [v + 1, v + 2]
            }
            let tree = try #require(
                numbers.searchTree(
                    from: 0,
                    using: .dijkstra(weight: .unit).excluding([1]).stoppingAfterExpanding(3)
                )
            )
            #expect(expanded.count == 3)
            #expect(Set(expanded) == Set(tree.vertices()))
            #expect(!tree.contains(vertex: 1))
            #expect(tree.parent(of: 2) == 0)
            #expect(tree.vertexCount == 3)
            #expect(expanded.count == 3)
        }

        @Test func siblingsFollowSettlementAndAParallelEdgeCanReplaceTheFirst() throws {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 8)
                (0, 2, 1)
                (0, 1, 3)
                (2, 3, 1)
            }
            let tree = try #require(graph.searchTree(from: 0, using: .dijkstra(weight: .value)))
            let siblings = Array(tree.children(of: 0))
            #expect(siblings == [2, 1])
            #expect(Array(tree.vertices()) == [0, 2, 3, 1])
            let chosen = try #require(tree.edge(from: 0, to: 1))
            let earlier = try #require(graph.outgoingEdges(of: 0).first { graph[$0] == 8 })
            #expect(tree[chosen] == 3)
            #expect(tree.source(of: earlier) == nil)
        }

        @Test func cancellationDiscardsTheSettledPrefix() async {
            let task = Task {
                var reads = 0
                let graph = LazyIncidenceGraph { (v: Int) in
                    reads += 1
                    if reads == 3 { withUnsafeCurrentTask { $0?.cancel() } }
                    return v < 50 ? [v + 1] : []
                }
                do {
                    _ = try graph.withTaskCancellation { $0.searchTree(from: 0, using: .dijkstra(weight: .unit)) }
                    return false
                } catch is CancellationError {
                    return reads == 3
                } catch {
                    return false
                }
            }
            #expect(await task.value)
        }

        // An external strategy needs only its search implementation. The
        // SearchTreeAlgorithm default indexes the emitted settled visits.
        private struct LocalRoads: SearchTreeAlgorithm {
            typealias Graph = WeightedGraph<Int, UInt>
            typealias Event = Dijkstra<Graph, UInt>.Event

            func search(
                from source: Int,
                in graph: Graph,
                observation: AlgorithmObservation<Event>?
            ) -> ObservedAlgorithm<DijkstraVisits<Graph, UInt>> {
                Dijkstra<Graph, UInt>(weight: .value)
                    .withinCost(2).search(from: source, in: graph, observation: observation)
            }
        }

        @Test func clientStrategyInheritsTreeConstruction() throws {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 1)
                (1, 2, 1)
                (0, 3, 5)
            }
            let tree = try #require(graph.searchTree(from: 0, using: LocalRoads()))
            #expect(Array(tree.vertices()) == [0, 1, 2])
            #expect(tree.parent(of: 2) == 1)
        }
    }
#endif
