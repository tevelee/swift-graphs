#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import Testing

    struct StrictDOTExportTests {
        private let formatter = GraphFormatter()

        @Test(arguments: [true, false])
        func parallelEdgesAndRepeatedLoopsRequireOrdinaryDOT(directed: Bool) throws {
            for target in ["A", "B"] {
                let routes = WeightedGraph<String, Int> {
                    ("A", target, 12)
                    ("A", "C", 18)
                    ("A", target, 24)
                }
                do {
                    _ = try formatter.string(from: routes, using: .dot(directed: directed, strict: true))
                    Issue.record("Strict DOT would merge two edges")
                } catch SerializationError.invalidFormat(let message) {
                    let op = directed ? "->" : "--"
                    #expect(message.contains("A \(op) \(target)"))
                    #expect(message.contains("strict: false"))
                }
                let data = try formatter.format(routes, using: .dot(directed: directed))
                var restored = WeightedGraph<String, Int>()
                try formatter.read(data, using: .dot(), into: &restored)
                #expect(restored.edges().map { restored[$0] } == [12, 18, 24])
            }
        }

        @Test func strictDOTDistinguishesOppositeEdgesOnlyWhenDirected() throws {
            let routes = WeightedGraph<String, Int> {
                ("B", "A", 12)
                ("A", "B", 24)
                ("B", "B", 9)
            }
            let text = try formatter.string(from: routes, using: .dot(strict: true))
            #expect(text.hasPrefix("strict digraph"))
            var copy = WeightedGraph<String, Int>()
            try formatter.read(text, using: .dot(), into: &copy)
            let saved = copy.edges().map { "\($0.source) > \($0.destination) = \(copy[$0])" }
            #expect(saved.sorted() == ["A > B = 24", "B > A = 12", "B > B = 9"])
            #expect(throws: SerializationError.self) {
                try formatter.format(routes, using: .dot(directed: false, strict: true))
            }
        }

        @Test func aStrictUndirectedExportKeepsTheOriginalEndpointOrder() throws {
            let input = WeightedGraph<String, Int> { ("Z", "A", 12) }
            let text = try formatter.string(from: input, using: .dot(directed: false, strict: true))
            #expect(text.contains(#"Z -- A [value="12"]"#))
        }

        @Test func theWriterStopsBeforeStylingTheConflictingEdge() throws {
            enum Minutes: EdgeProperty { static let defaultValue = 0 }
            var graph = AdjacencyList()
            let vertex = graph.addVertex()
            graph.addEdge(from: vertex, to: vertex)
            graph.addEdge(from: vertex, to: vertex)
            var calls = 0
            let format = DOTFormat<AdjacencyList>(strict: true).edgeAttributes { _ in
                calls += 1
                return [:]
            }
            #expect(throws: SerializationError.self) {
                try formatter.string(from: graph, using: format, edgeProperties: [Minutes.self])
            }
            #expect(calls == 1)
        }
    }
#endif
