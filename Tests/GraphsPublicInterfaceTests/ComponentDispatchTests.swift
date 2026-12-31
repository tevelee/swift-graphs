#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct ComponentDispatchTests {
        @Test func weakAndStrongComponentsReadTheGraphIndependently() {
            var reads = 0
            let graph = InlineGraph(edges: [(0, 1), (1, 2)]).filterEdges { _ in
                reads += 1
                return true
            }
            #expect(reads == 0)
            #expect(graph.connectedComponents().componentCount == 1)
            let afterWeak = reads
            #expect(afterWeak > 0)
            #expect(graph.stronglyConnectedComponents().componentCount == 3)
            #expect(reads > afterWeak)
        }

        @Test func strongDefaultsRespectTheAvailableDirections() {
            func outgoing<G: IncidenceGraph & VertexListGraph>(_ graph: G) -> [[Int]] where G.VertexDescriptor == Int {
                graph.stronglyConnectedComponents().components
            }
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 1)
                (1, 2, 1)
            }
            #expect(graph.stronglyConnectedComponents().components == [[0], [1], [2]])
            #expect(outgoing(graph) == [[2], [1], [0]])
        }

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
            let strategy = DepthFirstConnectedComponents<AdjacencyList>()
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
            let dfs = DepthFirstConnectedComponents<G>.dfs().observing(.vertexDiscovered) { _ in visits += 1 }
            #expect(graph.connectedComponents(using: dfs).componentCount == 1)
            #expect(visits == 2)
            #expect(graph.connectedComponents(using: .dfs()).componentCount == 1)
            #expect(graph.connectedComponents(using: .unionFind()).componentCount == 1)
            #expect(graph.stronglyConnectedComponents(using: .tarjan()).componentCount == 2)
            #expect(graph.stronglyConnectedComponents(using: .kosaraju()).componentCount == 2)
        }
    }
#endif
