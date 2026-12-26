#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import Testing

    struct GraphMLDocumentTests {
        @Test(arguments: [
            #"<report><node id="a"/><edge source="a" target="a"/></report>"#,
            #"<graphml xmlns="urn:other"><graph><node id="a"/></graph></graphml>"#,
            #"<report><graphml><graph><node id="a"/></graph></graphml></report>"#,
        ])
        func unrelatedXMLCannotAppendAGraph(_ text: String) throws {
            enum Count: VertexProperty { static let defaultValue = 0 }
            let formatter = GraphFormatter()
            var graph = AdjacencyList()
            let vertex = graph.addVertex { $0[Count.self] = 42 }
            #expect(throws: SerializationError.self) {
                try formatter.read(text, using: .graphML(), into: &graph)
            }
            #expect(throws: SerializationError.self) {
                try formatter.read(text, using: .graphML(), into: &graph, vertexProperties: [Count.self])
            }
            #expect(Array(graph.vertices()) == [vertex])
            #expect(graph[vertex][Count.self] == 42)
            #expect(graph.edgeCount == 0)

            var keyed = KeyedGraph<String, NoValue, NoValue>()
            keyed.addVertex("original")
            #expect(throws: SerializationError.self) {
                try formatter.read(text, using: .graphML(), into: &keyed)
            }
            #expect(keyed.vertices().elements == ["original"])
            #expect(keyed.edgeCount == 0)
        }

        @Test(arguments: [
            #"<graphml><graph><node id="a"/></graph></graphml>"#,
            #"<graphml xmlns="http://graphml.graphdrawing.org/xmlns"><graph><node id="a"/></graph></graphml>"#,
            #"<g:graphml xmlns:g="http://graphml.graphdrawing.org/xmlns"><g:graph><g:node id="a"/></g:graph></g:graphml>"#,
        ])
        func recognizesGraphMLAfterTheProlog(_ text: String) throws {
            var graph = KeyedGraph<String, NoValue, NoValue>()
            let document = #"<?xml version="1.0"?><!-- routes -->"# + text
            try GraphFormatter().read(document, using: .graphML(), into: &graph)
            #expect(graph.vertices().elements == ["a"])
        }
    }
#endif
