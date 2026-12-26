#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    @testable import Graphs
    import Testing
    import Foundation

    /// Tests for reading graphs back from serialized formats (string → graph).
    ///
    /// A correctly-implemented deserializer must round-trip: serializing a graph,
    /// reading it back, and re-serializing must reproduce the original output.
    struct SerializationDeserializationTests {

        // MARK: - JSON

        /// JSON structural round-trip: serialize → read → re-serialize must reproduce the original.
        @Test func jsonStructuralRoundTrip() throws {
            var original = AdjacencyList()
            let a = original.addVertex()
            let b = original.addVertex()
            let c = original.addVertex()
            original.addEdge(from: a, to: b)
            original.addEdge(from: b, to: c)
            original.addEdge(from: a, to: c)

            let formatter = GraphFormatter()
            let json = try formatter.string(from: original, using: .json(prettyPrint: true, includeMetadata: true))

            var restored = AdjacencyList()
            try formatter.read(json, using: .json(), into: &restored)

            #expect(restored.vertexCount == 3, "round-trip must preserve vertex count")
            #expect(restored.edgeCount == 3, "round-trip must preserve edge count")

            let reserialized = try formatter.string(from: restored, using: .json(prettyPrint: true, includeMetadata: true))
            #expect(reserialized == json, "structural round-trip must reproduce the original serialization")
        }

        /// Reading malformed JSON (not an object) must throw rather than silently produce an empty graph.
        @Test func jsonInvalidFormatThrows() {
            let formatter = GraphFormatter()
            var graph = AdjacencyList()
            #expect(throws: SerializationError.self) {
                try formatter.read("[1, 2, 3]", using: .json(), into: &graph)
            }
        }

        @Test(arguments: [("missing", "a"), ("a", "missing")])
        func unknownEndpointsDoNotAppendPartialGraphs(source: String, target: String) throws {
            enum Value: VertexProperty { static let defaultValue = 0 }
            let json = """
                {"vertices":[{"id":"a"}],"edges":[
                  {"source":"a","target":"a"},{"source":"\(source)","target":"\(target)"}
                ]}
                """
            let xml = """
                <graphml><graph edgedefault="directed">
                  <node id="a"/><edge source="a" target="a"/>
                  <edge source="\(source)" target="\(target)"/>
                </graph></graphml>
                """
            let formatter = GraphFormatter()
            var graph = AdjacencyList()
            let existing = graph.addVertex { $0[Value.self] = 42 }
            func checkUnknownEndpoint(_ read: () throws -> Void) throws {
                do {
                    try read()
                    Issue.record("Expected an unknown vertex reference")
                } catch SerializationError.unknownVertexReference(let id) {
                    #expect(id == "missing")
                }
            }
            try checkUnknownEndpoint {
                try formatter.read(json, using: .json(), into: &graph)
            }
            try checkUnknownEndpoint {
                try formatter.read(xml, using: .graphML(), into: &graph, vertexProperties: [Value.self])
            }
            #expect(Array(graph.vertices()) == [existing])
            #expect(graph[existing][Value.self] == 42)
            #expect(graph.edgeCount == 0)
        }

        @Test(arguments: [
            #"{"vertices":[{"id":"a"},42]}"#,
            #"{"vertices":{}}"#,
            #"{"edges":null}"#,
            #"{"vertices":[{"id":"a"}],"edges":[{"source":"a","target":"a"},false]}"#,
            #"{"vertices":[{"id":"a"},{"id":7}]}"#,
            #"{"vertices":[{"id":"a"}],"edges":[{"source":"a","target":"a"},{"source":"a"}]}"#,
        ])
        func jsonRejectsMalformedCollections(text: String) {
            var graph = AdjacencyList()
            #expect(throws: SerializationError.self) {
                try GraphFormatter().read(text, using: .json(), into: &graph)
            }
            #expect(graph.vertexCount == 0)
            #expect(graph.edgeCount == 0)
        }

        @Test func importedEdgesUseNewDescriptorsInFileOrder() throws {
            let formatter = GraphFormatter()
            var graph = AdjacencyList()
            let existing = graph.addVertex()
            let json = """
                {"vertices":[{"id":"1"},{"id":"0"}],"edges":[
                  {"source":"0","target":"1"},{"source":"1","target":"1"}
                ]}
                """
            let xml = """
                <graphml><graph edgedefault="directed">
                  <edge source="0" target="1"/><edge source="1" target="1"/>
                  <node id="1"/><node id="0"/>
                </graph></graphml>
                """
            try formatter.read(json, using: .json(), into: &graph)
            try formatter.read(xml, using: .graphML(), into: &graph)
            let vertices = Array(graph.vertices())
            try #require(vertices.count == 5)
            #expect(vertices.first == existing)
            #expect(graph.edges().map { graph.source(of: $0) } == [vertices[2], vertices[1], vertices[4], vertices[3]])
            #expect(graph.edges().map { graph.destination(of: $0) } == [vertices[1], vertices[1], vertices[3], vertices[3]])
        }

        @Test func duplicateVertexIDsCannotRedirectEdges() {
            var graph = AdjacencyList()
            let formatter = GraphFormatter()
            let json = #"{"vertices":[{"id":"a"},{"id":"a"}],"edges":[{"source":"a","target":"a"}]}"#
            let xml = """
                <graphml><graph edgedefault="directed">
                  <node id="a"/><node id="a"/><edge source="a" target="a"/>
                </graph></graphml>
                """
            #expect(throws: SerializationError.self) { try formatter.read(json, using: .json(), into: &graph) }
            #expect(throws: SerializationError.self) { try formatter.read(xml, using: .graphML(), into: &graph) }
            #expect(graph.vertexCount == 0)
        }

        // MARK: - GraphML

        /// A file can be larger than 10 MB. Text that spans two pieces of the input stays intact.
        @Test func graphMLReadsLargeFiles() throws {
            let label = String(repeating: "né日😀", count: 1_000)
            let nodes = (0 ..< 1_000).map { #"<node id="\#($0)"><data key="value">\#(label)<![CDATA[\#(label)]]></data></node>"# }.joined()
            let text = #"<graphml><graph>\#(nodes)<edge source="0" target="999"/></graph></graphml>"#
            #expect(text.utf8.count > 20_000_000)

            var graph = KeyedGraph<Int, String, NoValue>()
            try GraphFormatter().read(text, using: .graphML(), into: &graph)
            #expect(Array(graph.vertices()) == Array(0 ..< 1_000))
            #expect(graph.vertices().allSatisfy { graph[$0] == label + label })
            #expect(graph.edges().map { [$0.source, $0.destination] } == [[0, 999]])
        }

        /// GraphML structural round-trip: serialize → read → re-serialize must reproduce the original.
        @Test func graphMLStructuralRoundTrip() throws {
            var original = AdjacencyList()
            let a = original.addVertex()
            let b = original.addVertex()
            let c = original.addVertex()
            original.addEdge(from: a, to: b)
            original.addEdge(from: b, to: c)

            let formatter = GraphFormatter()
            let xml = try formatter.string(from: original, using: .graphML(directed: true, includeSchema: true))

            var restored = AdjacencyList()
            try formatter.read(xml, using: .graphML(), into: &restored)

            #expect(restored.vertexCount == 3, "round-trip must preserve vertex count")
            #expect(restored.edgeCount == 2, "round-trip must preserve edge count")

            let reserialized = try formatter.string(from: restored, using: .graphML(directed: true, includeSchema: true))
            #expect(reserialized == xml, "GraphML round-trip must reproduce the original serialization")
        }

        @Test(arguments: [
            #"<node/>"#,
            #"<node id="a"/><edge source="a"/>"#,
            #"<node id="a"/><edge target="a"/>"#,
        ])
        func graphMLRejectsIncompleteElements(elements: String) {
            var graph = AdjacencyList()
            let text = #"<graphml><graph edgedefault="directed">\#(elements)</graph></graphml>"#
            #expect(throws: SerializationError.self) {
                try GraphFormatter().read(text, using: .graphML(), into: &graph)
            }
            #expect(graph.vertexCount == 0)
        }

        /// A damaged file must throw instead of giving part of its graph, and the graph stays as it was.
        @Test(arguments: [
            "<graphml><graph><node id=",
            #"<graphml><graph><node id="a"/><node id="b"/><edge source="a" target="b"/>"#,
            #"<graphml><graph><node id="a"/><node id="b"/><edge source="a" tar"#,
            #"<graphml><graph><node id="a"/></graph></graphml"#,
            #"<graphml><graph><node id="a/><node id="b"/></graph></graphml>"#,
            #"<graphml><graph><node id="a"/></graph></graphml><graphml><graph><node id="b"/></graph></graphml>"#,
            #"<graphml><graph><node id="a"/></graph></graphml> end"#,
            #"<?xml version="1.0" encoding="UTF-8"?>"#,
            " ",
            "",
        ])
        func graphMLRejectsDamagedFiles(text: String) {
            var graph = AdjacencyList()
            graph.addVertex()
            #expect(throws: SerializationError.self) {
                try GraphFormatter().read(text, using: .graphML(), into: &graph)
            }
            #expect(graph.vertexCount == 1)
        }

        /// Text in the wrong encoding must throw wherever it occurs, also in the name of an entity or an attribute.
        @Test(arguments: [
            #"<node id="a&am\#u{E9};b"/>"#,
            #"<node id="a"/>&\#u{E9};"#,
            #"<node id="\#u{E9}"/>"#,
            #"<node id="a" \#u{E9}="1"/>"#,
            #"<\#u{E9} id="a"/>"#,
        ])
        func graphMLRejectsInvalidUTF8(element: String) throws {
            let text = "<graphml><graph>\(element)</graph></graphml>"
            let latin1 = try #require(text.data(using: .isoLatin1))
            var graph = AdjacencyList()
            #expect(throws: SerializationError.self) {
                try GraphFormatter().read(latin1, using: .graphML(), into: &graph)
            }
            #expect(graph.vertexCount == 0)
        }

        /// A damaged declaration names no encoding, so text that is not UTF-8 must throw.
        @Test(arguments: [
            #"<?xml version="1.0" encoding="ISO-885>"#,
            #"<?xml version="1.0" encoding="ISO-ding="ISO-8859-1"?>"#,
            "<\u{FF}?xml version=\"1.0\" encoding=\"ISO-8859-1\"?>",
        ])
        func graphMLRejectsDamagedDeclarations(declaration: String) throws {
            let text = declaration + "<!-- \u{E9} --><graphml><graph/></graphml>"
            let latin1 = try #require(text.data(using: .isoLatin1))
            var graph = AdjacencyList()
            #expect(throws: SerializationError.self) {
                try GraphFormatter().read(latin1, using: .graphML(), into: &graph)
            }
        }

        /// A file can declare another encoding, or mark UTF-16 with a byte order mark.
        @Test(arguments: [("ISO-8859-1", String.Encoding.isoLatin1), ("iso-8859-1", .isoLatin1), ("UTF-8", .utf8), ("UTF-16", .utf16)])
        func graphMLReadsDeclaredEncodings(name: String, encoding: String.Encoding) throws {
            let text = """
                <?xml version="1.0" encoding="\(name)"?>
                <graphml><graph><node id="é"/><node id="b"/><edge source="é" target="b"/></graph></graphml>
                """
            // In Swift 6.0, Foundation cannot convert Latin-1 text with a line break.
            let latin1 = Data(text.unicodeScalars.map { UInt8(truncatingIfNeeded: $0.value) })
            let data = try encoding == .isoLatin1 ? latin1 : #require(text.data(using: encoding))
            var graph = KeyedGraph<String, NoValue, NoValue>()
            try GraphFormatter().read(data, using: .graphML(), into: &graph)
            #expect(Array(graph.vertices()) == ["é", "b"])
            #expect(graph.edges().map { [$0.source, $0.destination] } == [["é", "b"]])
        }

        #if os(Linux)
            /// FoundationXML reports these as errors, but the XML is well formed. Other platforms use a different parser.
            @Test(arguments: [
                #"<!DOCTYPE graphml SYSTEM "graphml.dtd"><graphml><graph><node id="a"><data key="d">x&nbsp;y</data></node></graph></graphml>"#,
                #"<graphml><graph><node id="a" y:color="red"/></graph></graphml>"#,
                #"<?xml-tool x?><graphml><graph><node id="a"/></graph></graphml>"#,
                #"<graphml><!--<?a?>--><graph><node id="a"><data key="d"><![CDATA[<?a?>]]></data></node></graph></graphml>"#,
                ##"<!DOCTYPE graphml [<!ATTLIST node kind CDATA "&#60;">]><graphml><graph><node id="a"/></graph></graphml>"##,
                #"<!-- <!DOCTYPE graphml [<!ATTLIST node kind CDATA #IMPLIED>]> --><graphml><graph><node id="a"/></graph></graphml>"#,
            ])
            func graphMLReadsFilesWithWarnings(text: String) throws {
                var graph = AdjacencyList()
                try GraphFormatter().read(text, using: .graphML(), into: &graph)
                #expect(graph.vertexCount == 1)
            }

            /// An entity that the file defines itself can be part of an id.
            @Test func graphMLReadsDeclaredEntities() throws {
                let text = #"<!DOCTYPE graphml [<!ENTITY name "a">]><graphml><graph><node id="&name;"/></graph></graphml>"#
                var graph = KeyedGraph<String, NoValue, NoValue>()
                try GraphFormatter().read(text, using: .graphML(), into: &graph)
                #expect(Array(graph.vertices()) == ["a"])
            }

            /// FoundationXML stops the process for each of these. Except for the first, the XML is well formed.
            @Test(
                arguments: [
                    "<?<?a?><graphml/>",
                    "<?a?><graphml/>",
                    "<graphml><?a?></graphml>",
                    #"<!DOCTYPE graphml [<?a?>]><graphml/>"#,
                    #"<!DOCTYPE graphml [<!ATTLIST node id CDATA #REQUIRED>]><graphml/>"#,
                    #"<!DOCTYPE graphml [<!ATTLIST node kind CDATA #IMPLIED>]><graphml/>"#,
                    #"<!DOCTYPE graphml [<!NOTATION n SYSTEM "x">]><graphml/>"#,
                    #"<!DOCTYPE graphml [<!ENTITY e SYSTEM "x" NDATA n>]><graphml/>"#,
                    #"<!DOCTYPE graphml [<!ENTITY e "<!--">]><graphml><?a?><!-- --></graphml>"#,
                    ##"<!DOCTYPE graphml [<!ENTITY e "&#60;?a?>">]><graphml>&e;</graphml>"##,
                    ##"<!DOCTYPE graphml [<!ENTITY e "&#x03C;&#63;a?>">]><graphml>&e;</graphml>"##,
                ],
                [String.Encoding.utf8, .utf16, .utf32LittleEndian, .utf32BigEndian]
            )
            func graphMLRejectsUnsupportedMarkup(text: String, encoding: String.Encoding) throws {
                let data = try #require(text.data(using: encoding))
                var graph = AdjacencyList()
                #expect(throws: SerializationError.self) {
                    try GraphFormatter().read(data, using: .graphML(), into: &graph)
                }
            }
        #endif

        // MARK: - DOT

        /// DOT structural round-trip: serialize → read → re-serialize must reproduce the original.
        @Test func dotStructuralRoundTrip() throws {
            var original = AdjacencyList()
            let a = original.addVertex()
            let b = original.addVertex()
            let c = original.addVertex()
            original.addEdge(from: a, to: b)
            original.addEdge(from: b, to: c)
            original.addEdge(from: a, to: c)

            let formatter = GraphFormatter()
            let dot = try formatter.string(from: original, using: .dot(directed: true, graphName: "G"))

            var restored = AdjacencyList()
            try formatter.read(dot, using: .dot(), into: &restored)

            #expect(restored.vertexCount == 3, "round-trip must preserve vertex count")
            #expect(restored.edgeCount == 3, "round-trip must preserve edge count")

            let reserialized = try formatter.string(from: restored, using: .dot(directed: true, graphName: "G"))
            #expect(reserialized == dot, "DOT round-trip must reproduce the original serialization")
        }

        /// The DOT parser must treat a quoted identifier with spaces as a single token,
        /// and match the same quoted id used as a node and as an edge endpoint.
        @Test func dotParsesQuotedIdentifiers() throws {
            let dot = """
                digraph G {
                  "New York";
                  "Los Angeles";
                  "New York" -> "Los Angeles";
                }
                """
            var graph = AdjacencyList()
            let formatter = GraphFormatter()
            try formatter.read(dot, using: .dot(), into: &graph)

            #expect(graph.vertexCount == 2, "quoted ids must produce two distinct vertices")
            #expect(graph.edgeCount == 1, "quoted-id endpoints must resolve to the declared nodes")
        }

        /// Semicolons and braces inside quoted strings belong to the string, not to the statement list.
        @Test func dotReaderKeepsSeparatorsInsideQuotes() throws {
            let dot = #"""
                digraph "a {graph}" {
                  "a;b";
                  "c";
                  "a;b" -> "c" [label="x;y [z] \"q;\""];
                }
                """#
            var graph = AdjacencyList()
            try GraphFormatter().read(dot, using: .dot(), into: &graph)

            #expect(graph.vertexCount == 2)
            #expect(graph.edgeCount == 1)
        }

        /// A combining mark can form one Swift Character with a neighboring DOT delimiter.
        @Test(arguments: ["\u{0301}", "\u{0600}", "\"\u{0301}", "\\\u{0301}", "\u{200D}//"])
        func dotRoundTripsAUnicodeSelfLoop(name: String) throws {
            let graph = InlineGraph<String, SimpleEdge<String>>(edges: [(name, name)])
            let formatter = GraphFormatter()
            let text = try formatter.string(from: graph, using: .dot(directed: true))
            var restored = AdjacencyList()
            try formatter.read(text, using: .dot(), into: &restored)
            #expect(restored.vertexCount == 1)
            #expect(restored.edgeCount == 1)
        }

        @Test func dotAcceptsWindowsLineBreaksBetweenEndpoints() throws {
            var graph = AdjacencyList()
            try GraphFormatter().read("digraph G { a;\r\nb;\r\na\r\n->\r\nb; }", using: .dot(), into: &graph)
            #expect(graph.vertexCount == 2)
            #expect(graph.edgeCount == 1)
        }

        /// Comments in every DOT style are ignored, including separators and quotes inside them.
        @Test func dotReaderIgnoresComments() throws {
            let dot = #"""
                # 1 "graph.gv"
                digraph G { // a; b
                  /* "x; */ a;
                  b; // c -> d
                  a -> /* e; */ b;
                # f -> g;
                  "c//d";
                }
                """#
            var graph = AdjacencyList()
            try GraphFormatter().read(dot, using: .dot(), into: &graph)

            #expect(graph.vertexCount == 3)
            #expect(graph.edgeCount == 1)
        }

        /// Graphviz separates attributes with `;` as well as `,`. Found by `dotReaderIgnoresAttributesAndDefaultStatements`.
        @Test func dotReaderKeepsSeparatorsInsideAttributeBlocks() throws {
            let dot = #"""
                digraph G {
                  a [color=red; style=dashed];
                  a -> b [weight=3; label="x"];
                }
                """#
            var graph = AdjacencyList()
            try GraphFormatter().read(dot, using: .dot(), into: &graph)

            #expect(graph.vertexCount == 2)
            #expect(graph.edgeCount == 1)
        }

        /// Default statements need no space before `[`, and DOT keywords ignore case.
        /// Found by `dotReaderIgnoresAttributesAndDefaultStatements`.
        @Test func dotReaderIgnoresDefaultStatementsInEveryForm() throws {
            let dot = "digraph G {\n  node[shape=box];\n  EDGE\t[style=dashed];\n  Graph [rankdir=LR];\n  a -> b;\n}"
            var graph = AdjacencyList()
            try GraphFormatter().read(dot, using: .dot(), into: &graph)

            #expect(graph.vertexCount == 2)
            #expect(graph.edgeCount == 1)
        }
    }
#endif
