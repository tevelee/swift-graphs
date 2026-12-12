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

        @Test func componentHandlersRunInAttachmentOrderBeforeTheInvocationHandler() {
            var graph = AdjacencyList()
            graph.addVertex()
            var handlers: [Int] = []
            let strategy = DFSConnectedComponentsAlgorithm<AdjacencyList>()
                .observing(.vertexDiscovered) { _ in handlers.append(1) }
                .observing(.vertexDiscovered) { _ in handlers.append(2) }
            _ = strategy.connectedComponents(
                in: graph,
                observation: .init { event in
                    if case .vertexDiscovered = event { handlers.append(3) }
                }
            )
            #expect(handlers == [1, 2, 3])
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
