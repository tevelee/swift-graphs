#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    import Graphs
    import Testing

    struct CompleteGraphInterfaceTests {
        @Test func utilityGraph() {
            let graph = CompleteGraph(leftCount: 3, rightCount: 3)
            #expect(graph.vertexCount == 6)
            #expect(graph.edgeCount == 9)
            #expect(Array(graph.undirected().successors(of: 4)).sorted() == [0, 1, 2])
            #if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
                #expect(!graph.isPlanar())
            #endif
        }

        @Test func rectangularAndEmptyPartitions() {
            for (m, n) in [(0, 0), (0, 2), (3, 0), (2, 4), (3, 3)] {
                let graph: CompleteGraph<Int> = CompleteGraph(leftCount: m, rightCount: n)
                let reference = CompleteBipartiteGraph(leftCount: m, rightCount: n)
                #expect(graph.vertices() == Array(reference.vertices()))
                #expect(Array(graph.edges()) == Array(reference.edges()))
                #expect(graph.edgeCount == reference.edgeCount)
                for v in -1 ... graph.vertexCount {
                    #expect(graph.inDegree(of: v) == reference.inDegree(of: v))
                    #expect(graph.outDegree(of: v) == reference.outDegree(of: v))
                    #expect(Array(graph.incomingEdges(of: v)) == Array(reference.incomingEdges(of: v)))
                    #expect(Array(graph.outgoingEdges(of: v)) == Array(reference.outgoingEdges(of: v)))
                    #expect(Array(graph.adjacentVertices(of: v)) == Array(reference.adjacentVertices(of: v)))
                    for w in -1 ... graph.vertexCount {
                        #expect(graph.edge(from: v, to: w) == reference.edge(from: v, to: w))
                    }
                }
            }
        }
    }
#endif
