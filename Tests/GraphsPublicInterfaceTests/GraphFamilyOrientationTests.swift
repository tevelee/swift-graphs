#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    import Graphs
    import Testing

    struct GraphFamilyOrientationTests {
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
