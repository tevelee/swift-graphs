#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import Testing

    struct SerializedIdentifierTests {
        private struct Input: VertexListGraph, EdgeListGraph, IncidenceGraph {
            let listing: AnyIterator<String>
            let vertexCount: Int
            let link: SimpleEdge<String>

            init(_ vertices: [String], from: String, to: String) {
                listing = AnyIterator(vertices.makeIterator())
                vertexCount = vertices.count
                link = .init(source: from, destination: to)
            }

            func vertices() -> AnyIterator<String> { listing }
            func edges() -> [SimpleEdge<String>] { [link] }
            func outgoingEdges(of vertex: String) -> [SimpleEdge<String>] { vertex == link.source ? [link] : [] }
            func source(of edge: SimpleEdge<String>) -> String? { edge.source }
            func destination(of edge: SimpleEdge<String>) -> String? { edge.destination }
        }

        @Test func writersValidateIdentifiersDuringTheirOnlyPass() throws {
            func check<F: SerializationFormat>(_ format: F) throws where F.G == Input {
                do {
                    _ = try format.serialize(Input(["a", "a"], from: "a", to: "a"))
                    Issue.record("Wrote a duplicate vertex identifier with \(F.self)")
                } catch SerializationError.invalidFormat(let detail) {
                    #expect(detail.contains("'a'"))
                }

                for (source, target) in [("a", "missing"), ("missing", "a")] {
                    do {
                        _ = try format.serialize(Input(["a"], from: source, to: target))
                        Issue.record("Wrote an undeclared endpoint with \(F.self)")
                    } catch SerializationError.unknownVertexReference(let id) {
                        #expect(id == "missing")
                    }
                }

                // Equal Swift strings can have different bytes. Readers may compare the bytes.
                let graph = Input(["é"], from: "e\u{301}", to: "é")
                let text = try GraphFormatter().string(from: graph, using: format)
                #expect(!text.unicodeScalars.contains("\u{301}"))
            }
            try check(.json())
            try check(.graphML())
            try check(.dot())
        }
    }
#endif
