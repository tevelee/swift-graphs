#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import Testing

    struct DOTStoredValueTests {
        private let formatter = GraphFormatter()

        @Test func stylesCannotReplaceStoredValues() throws {
            var graph = KeyedGraph<String, Int, Int>()
            graph["A"] = 12
            graph.addEdge(from: "A", to: "A", value: 380)
            let format = DOTFormat<KeyedGraph<String, Int, Int>>()
            func check(_ style: DOTFormat<KeyedGraph<String, Int, Int>>, domain: String) throws {
                do {
                    _ = try formatter.string(from: graph, using: style)
                    Issue.record("Expected a reserved attribute error for the stored \(domain) value")
                } catch SerializationError.invalidFormat(let message) {
                    #expect(message.contains(domain))
                    #expect(message.contains("value"))
                }
            }
            try check(format.nodeAttributes { _ in ["value": "99"] }, domain: "vertex")
            try check(format.edgeAttributes { _ in ["value": "99"] }, domain: "edge")
        }

        @Test func defaultsCannotFillMissingValues() throws {
            var graph = KeyedGraph<String, Int?, Int?>()
            graph["A"] = .some(nil)
            graph.addEdge(from: "A", to: "A", value: nil)
            #expect(throws: SerializationError.self) {
                try formatter.format(graph, using: .dot(defaultNodeAttributes: ["value": "99"]))
            }
            #expect(throws: SerializationError.self) {
                try formatter.format(graph, using: .dot(defaultEdgeAttributes: ["value": "99"]))
            }
        }

        @Test func onlyTheDomainWithStoredValuesReservesTheName() throws {
            let graph = WeightedGraph<String, Int> { ("A", "B", 380) }
            let format = DOTFormat<WeightedGraph<String, Int>>(graphAttributes: ["value": "network"], defaultNodeAttributes: ["value": "station"])
                .nodeAttributes { _ in ["value": "hub"] }
                .edgeAttributes { _ in ["label": "route"] }
            let text = try formatter.string(from: graph, using: format)
            #expect(text.contains(#"value="network""#))
            #expect(text.contains(#"value="station""#))
            #expect(text.contains(#"value="hub""#))
            #expect(text.contains(#"label="route""#))
            var copy = WeightedGraph<String, Int>()
            try formatter.read(text, using: .dot(), into: &copy)
            #expect(copy.edges().map { copy[$0] } == [380])
        }

        @Test func stylingAPropertyViewCannotReplaceItsStoredWeight() throws {
            enum Minutes: EdgeProperty { static let defaultValue = 0 }
            enum Station: VertexProperty { static let defaultValue = "" }
            let graph = WeightedGraph<String, Int> { ("A", "B", 380) }
                .withVertexProperty(for: Station.self) { vertex, _ in vertex }
                .withEdgeProperty(for: Minutes.self) { _, _ in 45 }
            #expect(throws: SerializationError.self) {
                try formatter.string(
                    from: graph,
                    using: .dot().edgeAttributes { _ in ["value": "99"] },
                    edgeProperties: [Minutes.self]
                )
            }
        }
    }
#endif
