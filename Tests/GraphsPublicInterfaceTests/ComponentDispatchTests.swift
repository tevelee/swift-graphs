#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct ComponentDispatchTests {
        @Test func factoriesAndObservationsUseTheSameGenericEntryPoints() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            graph.addEdge(from: a, to: b)
            check(graph)
        }

        private func check<G: BidirectionalGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable {
            var visits = 0
            let dfs = DFSConnectedComponentsAlgorithm<G>.dfs().observing(.vertexDiscovered) { _ in visits += 1 }
            #expect(graph.connectedComponents(using: dfs).componentCount == 1)
            #expect(visits == 2)
            #expect(graph.connectedComponents(using: .dfs()).componentCount == 1)
            #expect(graph.connectedComponents(using: .unionFind()).componentCount == 1)
            #expect(graph.stronglyConnectedComponents(using: .tarjan()).componentCount == 2)
            #expect(graph.stronglyConnectedComponents(using: .kosaraju()).componentCount == 2)
        }
    }
#endif
