#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct PrimDirectionTests {
        /// Prim followed outgoing edges only. From Paris it never saw the cheap edge that arrives there and kept 9 instead of 2.
        @Test func edgesThatArriveCount() throws {
            let roads = WeightedGraph<String, Int>(
                vertices: ["Paris", "Lyon", "Nice"],
                edges: [("Paris", "Lyon", 9), ("Lyon", "Paris", 2), ("Nice", "Lyon", 1)]
            )
            let tree = try #require(roads.minimumSpanningTree(using: .prim(weight: .value)))
            #expect(tree.totalWeight == 3)
            #expect(tree.edges().map(\.description) == ["Lyon → Paris", "Nice → Lyon"])
            #expect(tree.totalWeight == roads.minimumSpanningTree(using: .kruskal(weight: .value))?.totalWeight)
            let local = try #require(roads.minimumSpanningTree(using: .prim(weight: .value).startingAt("Nice")))
            #expect(local.vertexCount == 3 && local.totalWeight == 3)
            #expect(Array(roads.spanningTreeEdges(using: .prim(weight: .value))) == tree.edges())
        }

        @Test(arguments: 0 ..< 729)
        func everyOrientationMatchesTheUndirectedView(_ code: Int) {
            // Six unordered pairs, each absent or joined by one edge in either direction.
            var digits = code
            var edges: [(Int, Int, Int)] = []
            for u in 0 ..< 4 {
                for v in (u + 1) ..< 4 {
                    let weight = [3, 1, 2, 2, 1, 3][(u * 5 - u * (u + 1) / 2 + v - 1) % 6]
                    if digits % 3 == 1 { edges.append((u, v, weight)) }
                    if digits % 3 == 2 { edges.append((v, u, weight)) }
                    digits /= 3
                }
            }
            let graph = WeightedGraph<Int, Int>(vertices: Array(0 ..< 4), edges: edges)
            let forest = graph.minimumSpanningForest(using: .prim(weight: .value))
            let expected = graph.undirected().minimumSpanningForest(using: .prim(weight: .value))
            #expect(forest.totalWeight == expected.totalWeight)
            #expect(forest.edgeCount == expected.edgeCount)
            for start in 0 ..< 4 {
                let tree = graph.minimumSpanningTree(using: .prim(weight: .value, startVertex: start))
                let view = graph.undirected().minimumSpanningTree(using: .prim(weight: .value, startVertex: start))
                #expect(tree?.totalWeight == view?.totalWeight)
                #expect(tree.map { Set($0.vertices()) } == view.map { Set($0.vertices()) })
            }
        }

        /// A graph that stores each link in both directions gets a tree that leads away from the start.
        @Test func twoWayLinksLeadAwayFromTheStart() throws {
            let links = [(0, 1, 2), (1, 2, 2), (0, 2, 2), (2, 3, 1), (3, 4, 2), (1, 4, 1)]
            let graph = WeightedGraph<Int, Int>(edges: links.map { ($1, $0, $2) } + links)
            for start in 0 ..< 5 {
                let tree = try #require(graph.minimumSpanningTree(using: .prim(weight: .value).startingAt(start)))
                #expect(tree.totalWeight == 6)
                var reached: Set = [start]
                for edge in tree.edges() {
                    #expect(reached.contains(edge.source))
                    reached.insert(edge.destination)
                }
            }
        }

        @Test func tiesIncludeEdgesThatArrive() throws {
            let graph = WeightedGraph<Int, Int>(edges: [(0, 1, 4), (1, 0, 4)])
            let edges = Array(graph.edges())
            for preferred in edges {
                let prim = Prim<WeightedGraph<Int, Int>, Int>(weight: .value).breakingTies { first, _ in first == preferred }
                #expect(graph.minimumSpanningTree(using: prim)?.edges() == [preferred])
            }
            #expect(graph.minimumSpanningTree(using: .prim(weight: .value))?.edges() == [edges[0]])
        }

        private final class Input: IncidenceGraph, VertexListGraph {
            // Edge e leads from e + 1 to e, so no edge leaves the first vertex.
            var listings = 0
            var rows: [Int] = []
            var vertexCount: Int { 4 }

            func vertices() -> Range<Int> {
                listings += 1
                return 0 ..< 4
            }
            func outgoingEdges(of v: Int) -> [Int] {
                rows.append(v)
                return v > 0 ? [v - 1] : []
            }
            func outDegree(of v: Int) -> Int { v > 0 ? 1 : 0 }
            func source(of edge: Int) -> Int? { edge + 1 }
            func destination(of edge: Int) -> Int? { edge }
        }

        @Test func directedInputIsReadOnceBeforeTheFirstEdge() {
            let graph = Input()
            let edges = graph.spanningTreeEdges(using: .prim(weight: .uniform(1)))
            #expect(graph.listings == 0 && graph.rows.isEmpty)
            #expect(Array(edges) == [0, 1, 2])
            #expect(graph.listings == 1)
            #expect(graph.rows == [0, 1, 2, 3])
            #expect(Input().minimumSpanningTree(using: .prim(weight: .uniform(1), startVertex: 9)) == nil)
        }

        @Test func cancellationInTheCostStopsTheSearch() async {
            for stop in 1 ... 3 {
                await Task {
                    var calls = 0
                    try? Input().withTaskCancellation { graph in
                        let forest = graph.minimumSpanningForest(
                            using: .prim(
                                weight: .init { _, _ in
                                    calls += 1
                                    if calls == stop { withUnsafeCurrentTask { $0?.cancel() } }
                                    return 1
                                }
                            )
                        )
                        #expect(forest.edgeCount == 0)
                    }
                    #expect(calls == stop)
                }.value
            }
        }
    }
#endif
