#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import Testing

    struct SparsePropertyImportTests {
        private final class Store<Key: Hashable, Value>: MutablePropertyMap {
            var values: [Key: Value] = [:]
            var reads = 0
            var writes = 0
            let fallback: Value

            init(_ fallback: Value) { self.fallback = fallback }

            subscript(key: Key) -> Value {
                get {
                    reads += 1
                    return values[key] ?? fallback
                }
                set {
                    writes += 1
                    values[key] = newValue
                }
            }

            func removeValue(forKey key: Key, defaultValue: @autoclosure () -> Value) { values[key] = nil }
        }

        private typealias Edges = OrderedEdgeStorage<OrderedVertexStorage.Vertex>
        private typealias Network = StorageBackedAdjacencyList<
            OrderedVertexStorage, Edges, Store<OrderedVertexStorage.Vertex, VertexPropertyValues>, Store<Edges.Edge, EdgePropertyValues>
        >
        private enum Count: VertexProperty, EdgeProperty { static let defaultValue = 0 }
        private enum Fare: VertexProperty, EdgeProperty { static let defaultValue = 0 }
        private enum Note: VertexProperty, EdgeProperty { static let defaultValue = "" }

        @Test func aFailedDecodeSkipsTheSetterForThatElement() throws {
            let vertices = Store<OrderedVertexStorage.Vertex, VertexPropertyValues>(.init())
            let edges = Store<Edges.Edge, EdgePropertyValues>(.init())
            var graph = Network(vertexStorage: .init(), edgeStorage: .init(), vertexPropertyStorage: vertices, edgePropertyStorage: edges)
            let fields: [any GraphProperty.Type] = [Count.self, Fare.self]
            let input = "digraph { a -> b [Count=3,Fare=invalid] }"
            #expect(throws: SerializationError.self) {
                try GraphFormatter().read(input, using: .dot(), into: &graph, vertexProperties: fields, edgeProperties: fields)
            }
            #expect(graph.vertexCount == 0 && graph.edgeCount == 0)
            #expect(vertices.writes == 0)
            #expect(edges.writes == 0)
        }

        @Test func onlyMatchingRecordsReachThePropertyStore() throws {
            let json = """
                {"vertices":[{"id":"a"},{"id":"b","properties":{"Note":"extra"}},{"id":"c","properties":{"Count":3,"Fare":4}}],
                 "edges":[{"source":"a","target":"b"},{"source":"a","target":"b","properties":{"Note":"extra"}},
                          {"source":"c","target":"c","properties":{"Count":5,"Fare":6}}]}
                """
            let dot = "digraph { a; b [Note=extra]; c [Count=3,Fare=4]; a -> b; a -> b [Note=extra]; c -> c [Count=5,Fare=6] }"
            let xml = """
                <graphml>
                  <key id="k" for="all" attr.name="Count"/>
                  <graph edgedefault="directed">
                    <node id="a"/><node id="b"><data key="Note">extra</data></node>
                    <node id="c"><data key="k">3</data><data key="Fare">4</data></node>
                    <edge source="a" target="b"/><edge source="a" target="b"><data key="Note">extra</data></edge>
                    <edge source="c" target="c"><data key="k">5</data><data key="Fare">6</data></edge>
                  </graph>
                </graphml>
                """

            func check<F: PropertyDeserializationFormat>(_ input: String, _ format: F) throws where F.G == Network {
                var defaults = VertexPropertyValues()
                defaults[Note.self] = "local"
                let vertices = Store<OrderedVertexStorage.Vertex, VertexPropertyValues>(defaults)
                let edges = Store<Edges.Edge, EdgePropertyValues>(.init())
                var graph = Network(vertexStorage: .init(), edgeStorage: .init(), vertexPropertyStorage: vertices, edgePropertyStorage: edges)
                let fields: [any GraphProperty.Type] = [Count.self, Fare.self]
                try GraphFormatter().read(input, using: format, into: &graph, vertexProperties: fields, edgeProperties: fields)
                #expect(vertices.reads == 1 && vertices.writes == 1)
                #expect(edges.reads == 1 && edges.writes == 1)
                #expect(graph.vertices().map { graph[$0][Count.self] } == [0, 0, 3])
                #expect(graph.vertices().map { graph[$0][Fare.self] } == [0, 0, 4])
                #expect(graph.vertices().allSatisfy { graph[$0][Note.self] == "local" })
                #expect(graph.edges().map { graph[$0][Count.self] } == [0, 0, 5])
                #expect(graph.edges().map { graph[$0][Fare.self] } == [0, 0, 6])
            }
            try check(json, .json())
            try check(dot, .dot())
            try check(xml, .graphML())
        }
    }
#endif
