#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import Testing

    struct ExportPropertyNameTests {
        private enum Mark: VertexProperty, EdgeProperty, SerializableProperty {
            static let defaultValue = 7
            static let name = "mark"
        }

        private enum OtherMark: VertexProperty, EdgeProperty, SerializableProperty {
            static let defaultValue: Int? = nil
            static let name = "mark"
        }

        @Test(arguments: [false, true])
        func distinctPropertiesCannotOverwriteEachOther(onEdges: Bool) throws {
            var graph = AdjacencyList()
            let vertex = graph.addVertex()
            graph.addEdge(from: vertex, to: vertex)
            let fields: [any GraphProperty.Type] = [Mark.self, OtherMark.self]

            func check<F: PropertySerializationFormat>(_ format: F) throws where F.G == AdjacencyList {
                do {
                    _ = try format.serialize(graph, vertexProperties: onEdges ? [] : fields, edgeProperties: onEdges ? fields : [])
                    Issue.record("Expected a duplicate name error for \(F.self)")
                } catch SerializationError.invalidFormat(let detail) {
                    #expect(detail.contains(Mark.name))
                    #expect(detail.contains(onEdges ? "edge" : "vertex"))
                }
            }
            try check(.json())
            try check(.dot())
        }

        @Test func dotValidatesNamesBeforeStylingAndPreservesOverrides() throws {
            var graph = AdjacencyList()
            let vertex = graph.addVertex()
            graph.addEdge(from: vertex, to: vertex)
            var visited = 0
            let format = DOTFormat<AdjacencyList>()
                .nodeAttributes { _ in
                    visited += 1
                    return ["mark": "12"]
                }
                .edgeAttributes { _ in ["mark": "23"] }
            #expect(throws: SerializationError.self) {
                try format.serialize(graph, vertexProperties: [Mark.self], edgeProperties: [Mark.self, OtherMark.self])
            }
            #expect(visited == 0)
            let data = try format.serialize(graph, vertexProperties: [Mark.self], edgeProperties: [Mark.self])
            #expect(visited == 1)
            var restored = AdjacencyList()
            try format.deserialize(data, into: &restored, vertexProperties: [Mark.self], edgeProperties: [Mark.self])
            #expect(restored.vertices().map { restored[$0][Mark.self] } == [12])
            #expect(restored.edges().map { restored[$0][Mark.self] } == [23])
        }

        @Test func graphMLUsesOnlyApplicableKeysFromASharedSelection() throws {
            enum Station: VertexProperty, SerializableProperty {
                static let defaultValue = ""
                static let name = "label"
            }
            enum Route: EdgeProperty, SerializableProperty {
                static let defaultValue = 0
                static let name = "label"
            }

            var graph = AdjacencyList()
            let vertex = graph.addVertex { $0[Station.self] = "Graz" }
            graph.addEdge(from: vertex, to: vertex) { $0[Route.self] = 4 }
            let fields: [any GraphProperty.Type] = [Route.self, Station.self]
            let format = GraphMLFormat<AdjacencyList>()
            let data = try format.serialize(graph, vertexProperties: fields, edgeProperties: fields)
            var restored = AdjacencyList()
            try format.deserialize(data, into: &restored, vertexProperties: fields, edgeProperties: fields)
            #expect(restored.vertices().map { restored[$0][Station.self] } == ["Graz"])
            #expect(restored.edges().map { restored[$0][Route.self] } == [4])
        }

        @Test func namesAreUniqueWithinEachDomain() throws {
            enum VertexMark: VertexProperty, SerializableProperty {
                static let defaultValue = 1
                static let name = "mark"
            }
            enum EdgeMark: EdgeProperty, SerializableProperty {
                static let defaultValue = 2
                static let name = "mark"
            }
            var graph = AdjacencyList()
            let vertex = graph.addVertex()
            graph.addEdge(from: vertex, to: vertex)
            let fields: [any GraphProperty.Type] = [VertexMark.self, EdgeMark.self, VertexMark.self, EdgeMark.self]
            func check<F: PropertySerializationFormat & PropertyDeserializationFormat>(_ format: F) throws where F.G == AdjacencyList {
                let data = try format.serialize(graph, vertexProperties: fields, edgeProperties: fields)
                var restored = AdjacencyList()
                try format.deserialize(data, into: &restored, vertexProperties: [Mark.self], edgeProperties: [Mark.self])
                #expect(restored.vertices().map { restored[$0][Mark.self] } == [1])
                #expect(restored.edges().map { restored[$0][Mark.self] } == [2])
            }
            try check(.json())
            try check(.dot())
        }
    }
#endif
