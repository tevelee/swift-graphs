#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    import Graphs
    import Testing

    struct GraphFamilyOrientationTests {
        @Test func increasingVertexNumbersGiveACompleteTopologicalOrder() {
            func check<G: TopologicallyOrderedGraph>(_ graph: G) where G.VertexDescriptor == Int, G.TopologicalOrder == Range<Int> {
                #expect(graph.topologicalOrder == 0 ..< graph.vertexCount)
                for source in graph.topologicalOrder {
                    for edge in graph.outgoingEdges(of: source) {
                        #expect(graph.destination(of: edge).map { source < $0 && $0 < graph.vertexCount } == true)
                    }
                }
            }

            for size in 0 ... 5 {
                check(HypercubeGraph(dimension: size))
                check(LadderGraph(rungCount: size + 1))
                for right in 0 ... 5 {
                    check(CompleteBipartiteGraph(leftCount: size, rightCount: right))
                }
            }
        }

        @Test func propagationUsesTheFamilyOrderThroughViews() {
            func routes<G: TopologicallyOrderedGraph>(_ graph: G, from start: Int) -> [Int: Int]? where G.VertexDescriptor == Int {
                graph.propagated(initial: { $0 == start ? 1 : 0 }, along: { count, _ in count }, combining: +)
            }

            let ladder = LadderGraph(rungCount: 5)
            #expect(routes(ladder, from: 0)?[9] == 5)
            #expect(routes(ladder.reversed(), from: 9)?[0] == 5)
            let cube = HypercubeGraph(dimension: 4)
            #expect(routes(cube, from: 0)?[15] == 24)
            #expect(routes(cube.filterVertices { $0 != 1 }, from: 0)?[15] == 18)
            let pairs = CompleteBipartiteGraph(leftCount: 2, rightCount: 3)
            #expect(routes(pairs, from: 0) == [0: 1, 1: 0, 2: 1, 3: 1, 4: 1])
        }

        @Test func petersenHasFifteenUnorderedPairs() {
            let graph = PetersenGraph()
            #expect(graph.edgeCount == 30)
            #expect(graph.undirected().edgeCount == 30)
            let simple = graph.filterEdges { $0.source < $0.destination }.undirected()
            #expect(simple.edgeCount == 15)
            for vertex in graph.vertices() {
                #expect(simple.outDegree(of: vertex) == 3)
            }
        }

        @Test func eachStoredOrientationIsAnEdge() {
            let pair = CompleteGraph(vertexCount: 2)
            #expect(!pair.undirected().isTree())
            #expect(pair.filterEdges { $0.source < $0.destination }.undirected().isTree())
            #expect(PathGraph(vertexCount: 2).undirected().isTree())
        }
    }
#endif
