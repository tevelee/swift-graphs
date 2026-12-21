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

        // MARK: - Reading

        private let vertexProperties: [any GraphProperty.Type] = [City.self, Note.self]
        private let edgeProperties: [any GraphProperty.Type] = [Distance.self]

        /// Reads `text` with both property lists and describes what came back.
        private func contents<F: PropertyDeserializationFormat>(
            of text: String,
            using format: F
        ) throws -> (vertices: [String], edges: [String]) where F.G == AdjacencyList {
            var graph = AdjacencyList()
            try GraphFormatter().read(
                text,
                using: format,
                into: &graph,
                vertexProperties: vertexProperties,
                edgeProperties: edgeProperties
            )
            let edges = graph.edges().map { edge in
                let ends = [graph.source(of: edge), graph.destination(of: edge)].map { $0.map { graph[$0].city } ?? "?" }
                return "\(ends[0]) → \(ends[1]): \(graph[edge].distance)"
            }
            return (graph.vertices().map { "\(graph[$0].city), \(graph[$0].note ?? "no note")" }, edges)
        }

        private let expectedVertices = ["Budapest, no note", "Vienna, via \"Győr\""]
        private let expectedEdges = ["Budapest → Vienna: 243.5"]

        @Test func jsonStringsPreserveEscapesAndDistinguishNullFromMissing() throws {
            enum Caption: VertexProperty { static let defaultValue: String? = "missing" }
            let saved = #"""
                {"vertices":[
                  {"id":"a","properties":{"Caption":"null"}},
                  {"id":"b","properties":{"Caption":null}},
                  {"id":"c","properties":{}},
                  {"id":"d","properties":{"Caption":"\u0000\n\"\\🍏"}},
                  {"id":"e","properties":{"Caption":""}}
                ]}
                """#
            let formatter = GraphFormatter()
            var graph = AdjacencyList()
            try formatter.read(saved, using: .json(), into: &graph, vertexProperties: [Caption.self])
            let expected: [String?] = ["null", nil, "missing", "\0\n\"\\🍏", ""]
            #expect(graph.vertices().map { graph[$0][Caption.self] } == expected)

            let output = try formatter.string(from: graph, using: .json(), vertexProperties: [Caption.self])
            var copy = AdjacencyList()
            try formatter.read(output, using: .json(), into: &copy, vertexProperties: [Caption.self])
            #expect(copy.vertices().map { copy[$0][Caption.self] } == expected)
        }

        @Test func jsonRestoresProperties() throws {
            let saved = try GraphFormatter().string(
                from: cities(),
                using: .json(),
                vertexProperties: vertexProperties,
                edgeProperties: edgeProperties
            )
            let restored = try contents(of: saved, using: .json())
            #expect(restored.vertices == expectedVertices)
            #expect(restored.edges == expectedEdges)
        }

        @Test func graphMLRestoresProperties() throws {
            let saved = try GraphFormatter().string(
                from: cities(),
                using: .graphML(),
                vertexProperties: vertexProperties,
                edgeProperties: edgeProperties
            )
            let restored = try contents(of: saved, using: .graphML())
            #expect(restored.vertices == expectedVertices)
            #expect(restored.edges == expectedEdges)
        }

        @Test func dotKeepsAttributeDelimitersSeparateFromCombiningMarks() throws {
            var graph = AdjacencyList()
            let vertex = graph.addVertex { $0.city = "\u{0301}" }
            graph.addEdge(from: vertex, to: vertex) { $0.distance = 2 }
            let text = try GraphFormatter().string(from: graph, using: .dot(), vertexProperties: [City.self], edgeProperties: [Distance.self])
            let restored = try contents(of: text, using: .dot())
            #expect(restored.vertices == ["\u{0301}, no note"])
            #expect(restored.edges == ["\u{0301} → \u{0301}: 2.0"])
        }

        @Test func dotRestoresProperties() throws {
            let saved = try GraphFormatter().string(
                from: cities(),
                using: .dot(),
                vertexProperties: vertexProperties,
                edgeProperties: edgeProperties
            )
            let restored = try contents(of: saved, using: .dot())
            #expect(restored.vertices == expectedVertices)
            #expect(restored.edges == expectedEdges)
        }

        @Test func onlyRequestedPropertiesAreRead() throws {
            let saved = try GraphFormatter().string(
                from: cities(),
                using: .json(),
                vertexProperties: vertexProperties,
                edgeProperties: edgeProperties
            )
            var graph = AdjacencyList()
            try GraphFormatter().read(Data(saved.utf8), using: .json(), into: &graph, vertexProperties: [City.self])
            #expect(graph.vertices().map { graph[$0].city } == ["Budapest", "Vienna"])
            #expect(graph.vertices().allSatisfy { graph[$0].note == nil })
            #expect(graph.edges().map { graph[$0].distance } == [0])
        }

        @Test func awkwardTextSurvivesEveryFormat() throws {
            let names = [
                "", " padded ", "a;b", "a]b", "[x=1]", "a -> b", "// no comment", "\\", "\\\"", "line\nbreak", "tab\t", "1.50", "true", "null", "é🎉", "<&>",
            ]
            var graph = AdjacencyList()
            for name in names { graph.addVertex { $0.city = name } }
            let formatter = GraphFormatter()

            var json = AdjacencyList()
            let jsonText = try formatter.string(from: graph, using: .json(), vertexProperties: [City.self])
            try formatter.read(jsonText, using: .json(), into: &json, vertexProperties: [City.self])
            #expect(json.vertices().map { json[$0].city } == names)

            var graphML = AdjacencyList()
            let graphMLText = try formatter.string(from: graph, using: .graphML(), vertexProperties: [City.self])
            try formatter.read(graphMLText, using: .graphML(), into: &graphML, vertexProperties: [City.self])
            #expect(graphML.vertices().map { graphML[$0].city } == names)

            var dot = AdjacencyList()
            let dotText = try formatter.string(from: graph, using: .dot(), vertexProperties: [City.self])
            try formatter.read(dotText, using: .dot(), into: &dot, vertexProperties: [City.self])
            #expect(dot.vertices().map { dot[$0].city } == names)
        }

        @Test func graphMLRecognizesPrefixedNamesAndIgnoresForeignElements() throws {
            let text = """
                <g:graphml xmlns:g="http://graphml.graphdrawing.org/xmlns" xmlns:x="urn:extension">
                  <g:key id="c" for="node" attr.name="City"><g:default>Vienna</g:default></g:key>
                  <g:graph edgedefault="directed">
                    <g:node id="a"><g:data key="c">Graz</g:data></g:node>
                    <x:node id="extra"/>
                    <g:node id="b"/>
                    <g:edge source="a" target="b"/>
                  </g:graph>
                </g:graphml>
                """
            let restored = try contents(of: text, using: .graphML())
            #expect(restored.vertices == ["Graz, no note", "Vienna, no note"])
            #expect(restored.edges == ["Graz → Vienna: 0.0"])
        }

        @Test func graphMLNestedDataStaysWithItsOwner() throws {
            let text = """
                <graphml>
                  <key id="c" for="all" attr.name="City" attr.type="string"/>
                  <graph edgedefault="directed">
                    <node id="a">
                      <data key="c">Graz</data>
                      <port name="p"><data key="c">Port</data></port>
                      <graph edgedefault="directed">
                        <data key="c">Graph</data>
                        <node id="b"><data key="c">Vienna</data></node>
                      </graph>
                    </node>
                  </graph>
                </graphml>
                """
            let restored = try contents(of: text, using: .graphML())
            #expect(restored.vertices == ["Graz, no note", "Vienna, no note"])
        }

        // MARK: - Files from other tools

        @Test(arguments: ["graph", "port", "hyperedge"])
        func graphMLDefaultsStayWithinTheirDomain(domain: String) throws {
            let text = """
                <graphml>
                  <key id="k" for="\(domain)" attr.name="distance in km"><default>9</default></key>
                  <key id="c" for="\(domain)" attr.name="City"><default>Wrong</default></key>
                  <key id="n" attr.name="Note"><default>OK</default></key>
                  <graph edgedefault="directed">
                    <node id="a"/>
                    <edge source="a" target="a"/>
                  </graph>
                </graphml>
                """
            let restored = try contents(of: text, using: .graphML())
            #expect(restored.vertices == [", OK"])
            #expect(restored.edges == [" → : 0.0"])
        }

        @Test func graphMLSharedPropertyNamesUseTheCurrentElementDomain() throws {
            enum Value: VertexProperty, EdgeProperty { static let defaultValue = 0 }
            let text = """
                <graphml>
                  <key id="Value" for="graph" attr.name="Value"><default>9</default></key>
                  <key id="v" for="node" attr.name="Value"><default>2</default></key>
                  <key id="e" for="edge" attr.name="Value"><default>3</default></key>
                  <graph edgedefault="directed">
                    <node id="a"><data key="Value">7</data></node>
                    <edge source="a" target="a"/>
                  </graph>
                </graphml>
                """
            var graph = AdjacencyList()
            try GraphFormatter().read(text, using: .graphML(), into: &graph, vertexProperties: [Value.self], edgeProperties: [Value.self])
            #expect(graph.vertices().map { graph[$0][Value.self] } == [2])
            #expect(graph.edges().map { graph[$0][Value.self] } == [3])
        }

        @Test func graphMLOverridesDoNotChangeSharedDefaults() throws {
            enum Value: VertexProperty, EdgeProperty { static let defaultValue = 0 }
            let text = """
                <graphml>
                  <graph edgedefault="directed">
                    <node id="a"><data key="v"><![CDATA[1]]></data></node>
                    <node id="b"/>
                    <node id="c"><data key="Value">3</data></node>
                    <edge source="a" target="b"><data key="e">4</data></edge>
                    <edge source="b" target="c"/>
                  </graph>
                  <key id="v" for="node" attr.name="Value"><default>2</default></key>
                  <key id="e" for="edge" attr.name="Value"><default><![CDATA[5]]></default></key>
                </graphml>
                """
            let formatter = GraphFormatter()
            for nodes in [false, true] {
                for edges in [false, true] {
                    var graph = AdjacencyList()
                    try formatter.read(
                        text,
                        using: .graphML(),
                        into: &graph,
                        vertexProperties: nodes ? [Value.self] : [],
                        edgeProperties: edges ? [Value.self] : []
                    )
                    #expect(graph.vertices().map { graph[$0][Value.self] } == (nodes ? [1, 2, 3] : [0, 0, 0]))
                    #expect(graph.edges().map { graph[$0][Value.self] } == (edges ? [4, 5] : [0, 0]))
                }
            }
        }

        @Test func graphMLUnrequestedDomainsStillReserveTheirKeyIDs() throws {
            enum Value: VertexProperty, EdgeProperty { static let defaultValue = 0 }
            let text = """
                <graphml>
                  <graph edgedefault="directed">
                    <node id="a"><data key="Value">7</data></node>
                    <edge source="a" target="a"><data key="Value">8</data></edge>
                  </graph>
                  <key id="Value" for="edge" attr.name="Value"/>
                </graphml>
                """
            var graph = AdjacencyList()
            try GraphFormatter().read(text, using: .graphML(), into: &graph, vertexProperties: [Value.self])
            #expect(graph.vertices().map { graph[$0][Value.self] } == [0])
            #expect(graph.edges().map { graph[$0][Value.self] } == [0])
        }

        @Test func graphMLDecodesOnlyTheSelectedValue() throws {
            let text = """
                <graphml>
                  <key id="km" for="edge" attr.name="distance in km"><default>invalid</default></key>
                  <graph edgedefault="directed">
                    <node id="a"/>
                    <edge source="a" target="a"><data key="km">8</data></edge>
                  </graph>
                </graphml>
                """
            var graph = AdjacencyList()
            try GraphFormatter().read(text, using: .graphML(), into: &graph, edgeProperties: [Distance.self])
            #expect(graph.edges().map { graph[$0].distance } == [8])
        }

        private enum FirstMark: VertexProperty, EdgeProperty, SerializableProperty {
            static let defaultValue = 0
            static let name = "mark"
        }

        private enum SecondMark: VertexProperty, EdgeProperty, SerializableProperty {
            static let defaultValue: Int? = nil
            static let name = "mark"
        }

        private let repeatedNames = """
            <graphml>
              <graph edgedefault="directed">
                <node id="a"><data key="a">3</data><data key="z">7</data></node>
                <node id="b"><data key="z">8</data></node>
                <edge source="a" target="b"><data key="z">4</data></edge>
              </graph>
              <key id="z" for="node" attr.name="mark"/>
              <key id="a" for="node" attr.name="mark"/>
              <key id="a" for="edge" attr.name="mark"><default>9</default></key>
              <key id="z" for="edge" attr.name="mark"/>
            </graphml>
            """

        @Test func graphMLMatchesRepeatedNamesInDeclarationOrderPerDomain() throws {
            var graph = AdjacencyList()
            let marks: [any GraphProperty.Type] = [FirstMark.self, SecondMark.self]
            try GraphFormatter().read(repeatedNames, using: .graphML(), into: &graph, vertexProperties: marks, edgeProperties: marks)
            #expect(graph.vertices().map { graph[$0][FirstMark.self] } == [7, 8])
            #expect(graph.vertices().map { graph[$0][SecondMark.self] } == [3, nil])
            #expect(graph.edges().map { graph[$0][FirstMark.self] } == [9])
            #expect(graph.edges().map { graph[$0][SecondMark.self] } == [4])
        }

        @Test func graphMLRejectsPartialMatchesBeforeAddingVertices() throws {
            var graph = AdjacencyList()
            let original = graph.addVertex()
            try #require(throws: SerializationError.self) {
                try GraphFormatter().read(repeatedNames, using: .graphML(), into: &graph, edgeProperties: [FirstMark.self])
            }
            #expect(Array(graph.vertices()) == [original])
            try GraphFormatter().read(repeatedNames, using: .graphML(), into: &graph, vertexProperties: [City.self])
            #expect(graph.vertexCount == 3)
            #expect(graph.edgeCount == 1)
        }

        @Test func graphMLRejectsExcessMatchesBeforeAddingVertices() throws {
            var graph = AdjacencyList()
            let marks: [any GraphProperty.Type] = [FirstMark.self, SecondMark.self, FirstMark.self]
            #expect(throws: SerializationError.self) {
                try GraphFormatter().read(repeatedNames, using: .graphML(), into: &graph, vertexProperties: marks)
            }
            #expect(graph.vertexCount == 0)
        }

        @Test func graphMLDefaultsAndLateKeysApply() throws {
            let text = """
                <graphml>
                  <graph edgedefault="directed">
                    <node id="a"><data key="name">Graz</data><data key="unknown">?</data></node>
                    <node id="b"/>
                    <edge source="a" target="b"><data key="km"> 12 </data></edge>
                    <edge source="b" target="a"/>
                  </graph>
                  <key id="name" for="all" attr.name="City" attr.type="string"><default>Unnamed</default></key>
                  <key id="km" for="edge" attr.name="distance in km" attr.type="double"><default>7.5</default></key>
                </graphml>
                """
            let restored = try contents(of: text, using: .graphML())
            #expect(restored.vertices == ["Graz, no note", "Unnamed, no note"])
            #expect(restored.edges == ["Graz → Unnamed: 12.0", "Unnamed → Graz: 7.5"])
        }

        /// Files written before 0.9 numbered vertex keys and edge keys separately, so both start at d0.
        @Test func graphMLKeysAreLookedUpPerElement() throws {
            let text = """
                <graphml>
                  <graph edgedefault="directed">
                    <key id="d0" for="node" attr.name="City" attr.type="string"/>
                    <key id="d0" for="edge" attr.name="distance in km" attr.type="string"/>
                    <node id="a"><data key="d0">1</data></node>
                    <edge source="a" target="a"><data key="d0">2</data></edge>
                  </graph>
                </graphml>
                """
            let restored = try contents(of: text, using: .graphML())
            #expect(restored.vertices == ["1, no note"])
            #expect(restored.edges == ["1 → 1: 2.0"])
        }

        @Test func dotDefaultsApplyToLaterElements() throws {
            let text = """
                digraph {
                  first [City=Early];
                  node [City="Default", shape=box]; edge ["distance in km"=3];
                  a -> b -> c ["distance in km" = 5 ; color=red];
                  c [City=Cegléd] [Note="two; blocks"];
                  c -> first;
                }
                """
            let restored = try contents(of: text, using: .dot())
            #expect(restored.vertices == ["Early, no note", "Default, no note", "Default, no note", "Cegléd, two; blocks"])
            #expect(
                restored.edges == ["Default → Default: 5.0", "Default → Cegléd: 5.0", "Cegléd → Early: 3.0"]
            )
        }

        @Test func dotLineBreakEscapesBecomeLineBreaks() throws {
            let restored = try contents(of: #"digraph { a [City="Two\nlines\l", Note="\\n \N"]; }"#, using: .dot())
            #expect(restored.vertices == ["Two\nlines\n, \\n \\N"])
        }

        // MARK: - Values

        private struct Position: Codable, Equatable, Sendable {
            var x: Double
            var tags: [String]
        }
        private enum Place: VertexProperty { static let defaultValue = Position(x: 0, tags: []) }
        private enum Identifier: VertexProperty { static let defaultValue: UUID? = nil }
        private enum Large: VertexProperty { static let defaultValue: UInt64 = 0 }
        private enum Flag: VertexProperty { static let defaultValue = false }
        private enum Opaque: VertexProperty {
            struct Value: Sendable {}
            static let defaultValue = Value()
        }

        @Test func jsonRestoresAnyCodableValue() throws {
            let id = UUID()
            let position = Position(x: 0.1 + 0.2, tags: ["a", "b"])
            var graph = AdjacencyList()
            graph.addVertex {
                $0[Place.self] = position
                $0[Identifier.self] = id
                $0[Large.self] = .max
                $0[Flag.self] = true
            }
            let properties: [any GraphProperty.Type] = [Place.self, Identifier.self, Large.self, Flag.self]
            let saved = try GraphFormatter().string(from: graph, using: .json(), vertexProperties: properties)
            var restored = AdjacencyList()
            try GraphFormatter().read(saved, using: .json(), into: &restored, vertexProperties: properties)
            let values = try restored[#require(restored.vertices().first)]
            #expect(values[Place.self] == position)
            #expect(values[Identifier.self] == id)
            #expect(values[Large.self] == .max)
            #expect(values[Flag.self])
        }

        @Test func textFormatsRestoreValuesWithAReadableForm() throws {
            let id = UUID()
            var graph = AdjacencyList()
            graph.addVertex {
                $0[Identifier.self] = id
                $0[Large.self] = .max
                $0[Flag.self] = true
            }
            let properties: [any GraphProperty.Type] = [Identifier.self, Large.self, Flag.self]
            let saved = try GraphFormatter().string(from: graph, using: .graphML(), vertexProperties: properties)
            var restored = AdjacencyList()
            try GraphFormatter().read(saved, using: .graphML(), into: &restored, vertexProperties: properties)
            let values = try restored[#require(restored.vertices().first)]
            #expect(values[Identifier.self] == id)
            #expect(values[Large.self] == .max)
            #expect(values[Flag.self])
        }

        private enum Population: VertexProperty { static let defaultValue: Int? = 27 }

        @Test(arguments: ["", "twelve", "12.5"])
        func malformedOptionalNumbersAreReported(_ text: String) {
            let formatter = GraphFormatter()
            let dot = "digraph { a [Population=\"\(text)\"] }"
            let xml = #"<graphml><graph><node id="a"><data key="Population">\#(text)</data></node></graph></graphml>"#
            #expect(throws: SerializationError.self) {
                var graph = AdjacencyList()
                try formatter.read(dot, using: .dot(), into: &graph, vertexProperties: [Population.self])
            }
            #expect(throws: SerializationError.self) {
                var graph = AdjacencyList()
                try formatter.read(xml, using: .graphML(), into: &graph, vertexProperties: [Population.self])
            }
        }

        @Test func optionalNumbersKeepMissingAndExplicitValuesDistinct() throws {
            var graph = AdjacencyList()
            let dot = #"digraph { a; b [Population=" 12 "]; c [Population=0] }"#
            try GraphFormatter().read(dot, using: .dot(), into: &graph, vertexProperties: [Population.self])
            #expect(graph.vertices().map { graph[$0][Population.self] } == [27, 12, 0])
        }

        @Test(arguments: ["null", "[]", "false", #""City""#])
        func jsonRequiresObjectsForRequestedProperties(_ raw: String) throws {
            let formatter = GraphFormatter()
            let vertex = #"{"vertices":[{"id":"a","properties":\#(raw)}]}"#
            let edge = #"{"vertices":[{"id":"a"}],"edges":[{"source":"a","target":"a","properties":\#(raw)}]}"#
            #expect(throws: SerializationError.self) {
                var graph = AdjacencyList()
                try formatter.read(vertex, using: .json(), into: &graph, vertexProperties: [City.self])
            }
            #expect(throws: SerializationError.self) {
                var graph = AdjacencyList()
                try formatter.read(edge, using: .json(), into: &graph, edgeProperties: [Distance.self])
            }
            var structure = AdjacencyList()
            try formatter.read(vertex, using: .json(), into: &structure)
            try formatter.read(edge, using: .json(), into: &structure, vertexProperties: [City.self])
            #expect(structure.vertexCount == 2)
            #expect(structure.edgeCount == 1)
        }

        @Test func failedPropertyReadsRemoveOnlyTheImportedVerticesAndEdges() throws {
            let formatter = GraphFormatter()
            let json = """
                {"vertices":[{"id":"a"},{"id":"b"}],"edges":[
                  {"source":"a","target":"b","properties":{"distance in km":2}},
                  {"source":"b","target":"b","properties":{"distance in km":"bad"}}]}
                """
            let xml = """
                <graphml><graph edgedefault="directed">
                  <node id="a"/><node id="b"/>
                  <edge source="a" target="b"><data key="km">2</data></edge>
                  <edge source="b" target="b"><data key="km">bad</data></edge>
                </graph><key id="km" for="edge" attr.name="distance in km"/></graphml>
                """
            let dot = #"digraph { a -> b ["distance in km"=2]; b -> b ["distance in km"=bad] }"#
            var graph = cities()
            let vertices = Array(graph.vertices())
            let edges = Array(graph.edges())
            func check<F: PropertyDeserializationFormat>(_ text: String, using format: F) throws where F.G == AdjacencyList {
                do {
                    try formatter.read(text, using: format, into: &graph, edgeProperties: [Distance.self])
                    Issue.record("Expected an invalid distance")
                } catch SerializationError.invalidFormat(let detail) {
                    #expect(detail.contains(Distance.name))
                }
                #expect(Array(graph.vertices()) == vertices)
                #expect(Array(graph.edges()) == edges)
                #expect(graph.vertices().map { graph[$0].city } == ["Budapest", "Vienna"])
                #expect(graph.edges().map { graph[$0].distance } == [243.5])
            }
            try check(json, using: .json())
            try check(xml, using: .graphML())
            try check(dot, using: .dot())
        }

        @Test func vertexFailurePreservesExistingMatrixContents() throws {
            var graph = AdjacencyMatrix()
            let existing = graph.addVertex { $0.city = "Budapest" }
            let added = graph.addEdge(from: existing, to: existing)
            let loop = try #require(added)
            let text = #"digraph { a [Population=12]; b [Population=bad] }"#
            #expect(throws: SerializationError.self) {
                try GraphFormatter().read(text, using: .dot(), into: &graph, vertexProperties: [Population.self])
            }
            #expect(Array(graph.vertices()) == [existing])
            #expect(Array(graph.edges()) == [loop])
            #expect(graph[existing].city == "Budapest")
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
            @Test func rejectedEdgesDoNotDecodeProperties() throws {
                var graph = BipartiteAdjacencyList()
                let text = #"digraph { a -> b ["distance in km"=bad] }"#
                try GraphFormatter().read(text, using: .dot(), into: &graph, edgeProperties: [Distance.self])
                #expect(graph.vertexCount == 2)
                #expect(graph.edgeCount == 0)
            }
        #endif

        @Test func valuesThatCannotBeReadAreReported() throws {
            func message(_ text: String, _ property: any GraphProperty.Type) -> String? {
                var graph = AdjacencyList()
                do {
                    try GraphFormatter().read(text, using: .json(), into: &graph, vertexProperties: [property])
                    return nil
                } catch {
                    return "\(error)"
                }
            }
            let text = #"{"vertices": [{"id": "a", "properties": {"Large": "many", "Opaque": 1, "Flag": 1, "City": false, "Note": 7}}]}"#
            #expect(message(text, Large.self)?.contains("Large") == true)
            #expect(message(text, City.self)?.contains("City") == true)
            #expect(message(text, Note.self)?.contains("Note") == true)
            #expect(message(text, Flag.self)?.contains("Flag") == true)
            #expect(message(text, Opaque.self) == "Property type 'Opaque' is not Codable")

            var graph = AdjacencyList()
            graph.addVertex { $0[Place.self] = Position(x: 1, tags: []) }
            let dot = try GraphFormatter().string(from: graph, using: .dot(), vertexProperties: [Place.self])
            #expect(throws: SerializationError.self) {
                var restored = AdjacencyList()
                try GraphFormatter().read(dot, using: .dot(), into: &restored, vertexProperties: [Place.self])
            }
        }
    }
#endif
