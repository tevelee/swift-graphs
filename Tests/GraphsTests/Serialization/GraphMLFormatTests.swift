#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    @testable import Graphs
    import Testing
    import Foundation
    #if canImport(FoundationXML)
        import FoundationXML
    #endif

    struct GraphMLFormatTests {
        @Test func emptyGraphWithoutSchema() throws {
            let graph = AdjacencyList()
            let formatter = GraphFormatter()

            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: false)
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <graph edgedefault="directed">
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func emptyGraphWithSchema() throws {
            let graph = AdjacencyList()
            let formatter = GraphFormatter()

            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: true)
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml xmlns="http://graphml.graphdrawing.org/xmlns" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="http://graphml.graphdrawing.org/xmlns http://graphml.graphdrawing.org/xmlns/1.0/graphml.xsd">
                  <graph edgedefault="directed">
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func simpleGraphWithoutProperties() throws {
            var graph = AdjacencyList()
            let v1 = graph.addVertex()
            let v2 = graph.addVertex()
            graph.addEdge(from: v1, to: v2)

            let formatter = GraphFormatter()
            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: false)
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <graph edgedefault="directed">
                    <node id="v0"/>
                    <node id="v1"/>
                    <edge source="v0" target="v1"/>
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func undirectedGraph() throws {
            var graph = AdjacencyList()
            let v1 = graph.addVertex()
            let v2 = graph.addVertex()
            graph.addEdge(from: v1, to: v2)

            let formatter = GraphFormatter()
            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: false, includeSchema: false)
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <graph edgedefault="undirected">
                    <node id="v0"/>
                    <node id="v1"/>
                    <edge source="v0" target="v1"/>
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func graphWithVertexProperties() throws {
            var graph = AdjacencyList()
            let v1 = graph.addVertex { $0.label = "A" }
            let v2 = graph.addVertex { $0.label = "B" }
            graph.addEdge(from: v1, to: v2)

            let formatter = GraphFormatter()
            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: false),
                vertexProperties: [Label.self]
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <key id="d0" for="node" attr.name="Label" attr.type="string"/>
                  <graph edgedefault="directed">
                    <node id="v0">
                      <data key="d0">A</data>
                    </node>
                    <node id="v1">
                      <data key="d0">B</data>
                    </node>
                    <edge source="v0" target="v1">
                    </edge>
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func graphWithEdgeProperties() throws {
            var graph = AdjacencyList()
            let v1 = graph.addVertex()
            let v2 = graph.addVertex()
            graph.addEdge(from: v1, to: v2) { $0.weight = 5.0 }

            let formatter = GraphFormatter()
            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: false),
                edgeProperties: [Weight.self]
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <key id="d0" for="edge" attr.name="Weight" attr.type="string"/>
                  <graph edgedefault="directed">
                    <node id="v0">
                    </node>
                    <node id="v1">
                    </node>
                    <edge source="v0" target="v1">
                      <data key="d0">5.0</data>
                    </edge>
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func graphWithBothProperties() throws {
            var graph = AdjacencyList()
            let v1 = graph.addVertex { $0.label = "Start" }
            let v2 = graph.addVertex { $0.label = "End" }
            graph.addEdge(from: v1, to: v2) {
                $0.label = "connects"
                $0.weight = 2.5
            }

            let formatter = GraphFormatter()
            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: false),
                vertexProperties: [Label.self],
                edgeProperties: [Label.self, Weight.self]
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <key id="d0" for="node" attr.name="Label" attr.type="string"/>
                  <key id="d1" for="edge" attr.name="Label" attr.type="string"/>
                  <key id="d2" for="edge" attr.name="Weight" attr.type="string"/>
                  <graph edgedefault="directed">
                    <node id="v0">
                      <data key="d0">Start</data>
                    </node>
                    <node id="v1">
                      <data key="d0">End</data>
                    </node>
                    <edge source="v0" target="v1">
                      <data key="d1">connects</data>
                      <data key="d2">2.5</data>
                    </edge>
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func graphWithSelectiveVertexProperties() throws {
            var graph = AdjacencyList()
            let v1 = graph.addVertex {
                $0.label = "A"
                $0.weight = 10.0
            }
            let v2 = graph.addVertex {
                $0.label = "B"
                $0.weight = 20.0
            }
            graph.addEdge(from: v1, to: v2)

            let formatter = GraphFormatter()
            // Only serialize label, not weight
            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: false),
                vertexProperties: [Label.self]
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <key id="d0" for="node" attr.name="Label" attr.type="string"/>
                  <graph edgedefault="directed">
                    <node id="v0">
                      <data key="d0">A</data>
                    </node>
                    <node id="v1">
                      <data key="d0">B</data>
                    </node>
                    <edge source="v0" target="v1">
                    </edge>
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func graphWithXMLSpecialCharacters() throws {
            var graph = AdjacencyList()
            let v1 = graph.addVertex { $0.label = "A & B" }
            let v2 = graph.addVertex { $0.label = "X < Y" }
            graph.addEdge(from: v1, to: v2) { $0.label = "quote\"test" }

            let formatter = GraphFormatter()
            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: false),
                vertexProperties: [Label.self],
                edgeProperties: [Label.self]
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <key id="d0" for="node" attr.name="Label" attr.type="string"/>
                  <key id="d1" for="edge" attr.name="Label" attr.type="string"/>
                  <graph edgedefault="directed">
                    <node id="v0">
                      <data key="d0">A &amp; B</data>
                    </node>
                    <node id="v1">
                      <data key="d0">X &lt; Y</data>
                    </node>
                    <edge source="v0" target="v1">
                      <data key="d1">quote&quot;test</data>
                    </edge>
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func disconnectedGraph() throws {
            var graph = AdjacencyList()
            let v1 = graph.addVertex()
            let v2 = graph.addVertex()
            _ = graph.addVertex()  // v3 is disconnected
            graph.addEdge(from: v1, to: v2)

            let formatter = GraphFormatter()
            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: false)
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <graph edgedefault="directed">
                    <node id="v0"/>
                    <node id="v1"/>
                    <node id="v2"/>
                    <edge source="v0" target="v1"/>
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        @Test func triangleGraph() throws {
            var graph = AdjacencyList()
            let v1 = graph.addVertex { $0.label = "A" }
            let v2 = graph.addVertex { $0.label = "B" }
            let v3 = graph.addVertex { $0.label = "C" }
            graph.addEdge(from: v1, to: v2)
            graph.addEdge(from: v2, to: v3)
            graph.addEdge(from: v3, to: v1)

            let formatter = GraphFormatter()
            let result = try formatter.string(
                from: graph,
                using: .graphML(directed: true, includeSchema: false),
                vertexProperties: [Label.self]
            )

            let expected = """
                <?xml version="1.0" encoding="UTF-8"?>
                <graphml>
                  <key id="d0" for="node" attr.name="Label" attr.type="string"/>
                  <graph edgedefault="directed">
                    <node id="v0">
                      <data key="d0">A</data>
                    </node>
                    <node id="v1">
                      <data key="d0">B</data>
                    </node>
                    <node id="v2">
                      <data key="d0">C</data>
                    </node>
                    <edge source="v0" target="v1">
                    </edge>
                    <edge source="v1" target="v2">
                    </edge>
                    <edge source="v2" target="v0">
                    </edge>
                  </graph>
                </graphml>
                """

            #expect(result == expected)
        }

        /// Identifiers that XML reserves, including whitespace an attribute would normalize, parse back unchanged.
        @Test func escapesIdentifiersThatXMLReserves() throws {
            let names = ["a\"b", "<", "&", "'", "a\nb", "a b", "a\tb", "c\r"]
            var graph = InlineGraph<String, SimpleEdge<String>>()
            for name in names { graph.addVertex(name) }
            graph.addEdge(from: "<", to: "a\nb")

            let xml = try GraphFormatter().string(from: graph, using: .graphML())
            let contents = try #require(GraphMLContents.parse(xml))

            #expect(contents.nodeIDs == names)
            #expect(contents.edges == [["<", "a\nb"]])
        }

        /// Property names and values that XML reserves parse back unchanged.
        @Test func escapesPropertyNamesAndValuesThatXMLReserves() throws {
            var graph = AdjacencyList()
            graph.addVertex { $0.label = "x\r\ny & <z> \"q\"" }

            let xml = try GraphFormatter().string(from: graph, using: .graphML(), vertexProperties: [Label.self, Tagged<Int>.self])
            let contents = try #require(GraphMLContents.parse(xml))

            #expect(contents.keyNames == ["Label", "Tagged<Int>"])
            #expect(contents.data == ["x\r\ny & <z> \"q\"", "tag"])
        }

        /// XML 1.0 has no way to write most control characters, so writing one throws instead of producing malformed output.
        @Test func rejectsCharactersXMLCannotHold() {
            var graph = InlineGraph<String, SimpleEdge<String>>()
            graph.addVertex("a\u{1}")

            #expect(throws: SerializationError.self) { try GraphFormatter().string(from: graph, using: .graphML()) }
        }

        @Test func resolvesPropertyNamesOncePerKey() async throws {
            var graph = AdjacencyList()
            let vertex = graph.addVertex()
            for _ in 0 ..< 32 {
                let neighbor = graph.addVertex()
                graph.addEdge(from: vertex, to: neighbor)
            }

            try await confirmation(expectedCount: 2) { read in
                let count: @Sendable () -> Void = { read() }
                try CountedName.$onRead.withValue(count) {
                    _ = try GraphFormatter().string(
                        from: graph,
                        using: .graphML(),
                        vertexProperties: [CountedName.self],
                        edgeProperties: [CountedName.self]
                    )
                }
            }
        }

        @Test func equalPropertyNamesKeepTheirOwnValuesAndKeyIds() throws {
            enum First: VertexProperty, EdgeProperty, SerializableProperty {
                static let defaultValue = 7
                static let name = "mark"
            }
            enum Second: VertexProperty, EdgeProperty, SerializableProperty {
                static let defaultValue: Int? = nil
                static let name = "mark"
            }

            var graph = AdjacencyList()
            let vertex = graph.addVertex { $0[Second.self] = 3 }
            graph.addEdge(from: vertex, to: vertex)
            let properties: [any GraphProperty.Type] = [First.self, Second.self]
            let xml = try GraphFormatter().string(
                from: graph,
                using: .graphML(),
                vertexProperties: properties,
                edgeProperties: properties
            )
            let contents = try #require(GraphMLContents.parse(xml))
            #expect(contents.keyNames == ["mark", "mark", "mark", "mark"])
            #expect(contents.keyIDs == ["d0", "d1", "d2", "d3"])
            #expect(contents.dataKeys == ["d0", "d1", "d2"])
            #expect(contents.data == ["7", "3", "7"])
        }

        /// Key ids are unique across node and edge keys, so each data element names exactly one key.
        @Test func keyIdsAreUniqueAcrossNodesAndEdges() throws {
            var graph = AdjacencyList()
            let a = graph.addVertex { $0.label = "A" }
            graph.addEdge(from: a, to: a) { $0.weight = 2 }

            let xml = try GraphFormatter().string(from: graph, using: .graphML(), vertexProperties: [Label.self], edgeProperties: [Weight.self])
            let contents = try #require(GraphMLContents.parse(xml))

            #expect(contents.keyIDs.count == 2)
            #expect(Set(contents.keyIDs).count == contents.keyIDs.count)
        }
    }

    private enum CountedName: VertexProperty, EdgeProperty, SerializableProperty {
        static let defaultValue = 0
        @TaskLocal static var onRead: (@Sendable () -> Void)?
        static var name: String {
            onRead?()
            return "counted"
        }
    }

    private enum Tagged<T>: VertexProperty {
        static var defaultValue: String { "tag" }
    }

    /// Node ids, edge endpoints, key names and data text, as Foundation's XML parser reads them.
    private final class GraphMLContents: NSObject, XMLParserDelegate {
        var nodeIDs: [String] = []
        var edges: [[String]] = []
        var keyNames: [String] = []
        var keyIDs: [String] = []
        var dataKeys: [String] = []
        var data: [String] = []
        private var text: String?

        static func parse(_ xml: String) -> GraphMLContents? {
            let parser = XMLParser(data: Data(xml.utf8))
            let contents = GraphMLContents()
            parser.delegate = contents
            return parser.parse() ? contents : nil
        }

        func parser(
            _ parser: XMLParser,
            didStartElement elementName: String,
            namespaceURI: String?,
            qualifiedName qName: String?,
            attributes: [String: String] = [:]
        ) {
            switch elementName {
                case "node": nodeIDs.append(attributes["id"] ?? "")
                case "edge": edges.append([attributes["source"] ?? "", attributes["target"] ?? ""])
                case "key":
                    keyNames.append(attributes["attr.name"] ?? "")
                    keyIDs.append(attributes["id"] ?? "")
                case "data":
                    dataKeys.append(attributes["key"] ?? "")
                    text = ""
                default: break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            text?.append(string)
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            if elementName == "data", let text {
                data.append(text)
                self.text = nil
            }
        }
    }
#endif
