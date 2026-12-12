#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    private enum City: VertexProperty { static let defaultValue = "" }
    private enum Note: VertexProperty { static let defaultValue: String? = nil }
    private enum Distance: EdgeProperty, SerializableProperty {
        static let defaultValue = 0.0
        static let name = "distance in km"
    }

    extension VertexPropertyValues {
        fileprivate var city: String {
            get { self[City.self] }
            set { self[City.self] = newValue }
        }
        fileprivate var note: String? {
            get { self[Note.self] }
            set { self[Note.self] = newValue }
        }
    }

    extension EdgePropertyValues {
        fileprivate var distance: Double {
            get { self[Distance.self] }
            set { self[Distance.self] = newValue }
        }
    }

    struct SavedPropertiesTests {
        private func cities() -> AdjacencyList {
            var graph = AdjacencyList()
            let budapest = graph.addVertex { $0.city = "Budapest" }
            let vienna = graph.addVertex {
                $0.city = "Vienna"
                $0.note = "via \"Győr\""
            }
            graph.addEdge(from: budapest, to: vienna) { $0.distance = 243.5 }
            return graph
        }

        @Test func everyFormatUsesTheDeclaredName() throws {
            let formatter = GraphFormatter()
            let json = try formatter.string(from: cities(), using: .json(), edgeProperties: [Distance.self])
            #expect(json.contains(#""distance in km" : 243.5"#))
            let graphML = try formatter.string(from: cities(), using: .graphML(), edgeProperties: [Distance.self])
            #expect(graphML.contains(#"attr.name="distance in km""#))
            let dot = try formatter.string(from: cities(), using: .dot(), edgeProperties: [Distance.self])
            #expect(dot.contains(#"["distance in km"="243.5"]"#))
        }

        @Test func textFormatsWriteOptionalValuesWithoutTheirWrapper() throws {
            let formatter = GraphFormatter()
            let graphML = try formatter.string(from: cities(), using: .graphML(), vertexProperties: [Note.self])
            #expect(graphML.contains("<data key=\"d0\">via &quot;Győr&quot;</data>"))
            #expect(graphML.components(separatedBy: "<data").count == 2, "only Vienna has a note")
            let dot = try formatter.string(from: cities(), using: .dot(), vertexProperties: [Note.self])
            #expect(dot.contains(#"v1 [Note="via \"Győr\""];"#))
            #expect(dot.contains("v0;"))
        }
    }
#endif
