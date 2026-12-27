#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    struct GraphMLTextTests {
        @Test func aMarkInsideAnIdentifierIsPartOfTheVertex() throws {
            let marked = "\u{FEFF}id"
            var graph = KeyedGraph<String, String, String>()
            graph[marked] = "\u{FEFF}\u{FEFF}name"
            graph["id"] = "name"
            graph.addEdge(from: marked, to: "id", value: "&\u{FEFF}edge")
            let formatter = GraphFormatter()
            let xml = try formatter.string(from: graph, using: .graphML())
            var copy = KeyedGraph<String, String, String>()
            try formatter.read(xml, using: .graphML(), into: &copy)
            #expect(Array(copy.vertices()) == [marked, "id"])
            #expect(copy[marked] == graph[marked])
            #expect(copy["id"] == graph["id"])
            #expect(copy[from: marked, to: "id"] == "&\u{FEFF}edge")
        }

        @Test func aLatin1IdentifierIsNotUTF8() throws {
            let xml = """
                <?xml version="1.0" encoding="ISO-8859-1"?>
                <graphml><graph><node id="ï»¿"><data key="value">&#65279;café</data></node></graph></graphml>
                """
            let data = Data(xml.unicodeScalars.map { UInt8($0.value) })
            var graph = KeyedGraph<String, String, NoValue>()
            try GraphFormatter().read(data, using: .graphML(), into: &graph)
            #expect(graph["ï»¿"] == "\u{FEFF}café")
        }

        @Test func cdataKeepsLeadingMarksInValuesAndDefaults() throws {
            let xml = """
                <graphml>
                  <key id="k" for="node" attr.name="value"><default><![CDATA[\u{FEFF}default]]></default></key>
                  <graph>
                    <node id="a"><data key="k">start<![CDATA[\u{FEFF}first]]>+<![CDATA[\u{FEFF}second]]></data></node>
                    <node id="b"/>
                  </graph>
                </graphml>
                """
            var graph = KeyedGraph<String, String, NoValue>()
            try GraphFormatter().read(xml, using: .graphML(), into: &graph)
            #expect(graph["a"] == "start\u{FEFF}first+\u{FEFF}second")
            #expect(graph["b"] == "\u{FEFF}default")
        }

        @Test(arguments: [String.Encoding.utf8, .utf16LittleEndian, .utf16BigEndian])
        func onlyTheFileSignatureIsDiscarded(encoding: String.Encoding) throws {
            let xml = """
                \u{FEFF}<graphml>
                  <key id="&#65279;k" for="node" attr.name="value"><default>&#xFEFF;default</default></key>
                  <graph>
                    <node id="&#x0fEfF;A"><data key="\u{FEFF}k">a&#065279;<![CDATA[\u{FEFF}&#xFEFF;]]>&amp;#65279;</data></node>
                    <node id="A"/>
                    <edge source="\u{FEFF}A" target="A"/>
                  </graph>
                </graphml>
                """
            let data = try #require(xml.data(using: encoding))
            var graph = KeyedGraph<String, String, NoValue>()
            try GraphFormatter().read(data, using: .graphML(), into: &graph)
            #expect(graph["\u{FEFF}A"] == "a\u{FEFF}\u{FEFF}&#xFEFF;&#65279;")
            #expect(graph["A"] == "\u{FEFF}default")
            #expect(graph.edges().map(\.source) == ["\u{FEFF}A"])
        }
    }
#endif
