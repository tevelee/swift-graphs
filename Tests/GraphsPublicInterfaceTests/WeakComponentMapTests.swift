#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    import Graphs
    import Testing

    struct WeakComponentMapTests {
        @Test func labelsOutgoingOnlyGraphsInIndexedStorage() {
            let graph = InlineGraph(edges: [(0, 1), (2, 1), (3, 3)])
            var labels = IndexedPropertyMap(count: 5, repeating: Int?.some(42))
            let count = graph.labelWeaklyConnectedComponents(storingIn: &labels)
            #expect(count == 2 && labels[0] == labels[2] && labels[1] != labels[3])
            #expect(labels[4] == 42)
        }

        @Test func labelsFollowIncomingEdgesAndIncludeIsolates() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            let isolated = graph.addVertex()
            graph.addEdge(from: b, to: a)
            graph.addEdge(from: b, to: c)
            graph.addEdge(from: a, to: a)
            var labels = DictionaryPropertyMap<AdjacencyList.VertexDescriptor, Int?>(defaultValue: 99)
            let count = graph.labelWeaklyConnectedComponents(storingIn: &labels)
            #expect(count == 2)
            #expect(labels[a] == labels[b] && labels[b] == labels[c])
            #expect(labels[a] != labels[isolated])
            #expect(Set(graph.vertices().compactMap { labels[$0] }) == [0, 1])
        }
    }
#endif
