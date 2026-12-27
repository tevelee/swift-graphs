#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    private struct Team: Codable, Equatable {
        var name: String
        var size: Int
    }

    private struct Opaque {}

    /// The values that a `KeyedGraph` stores belong to the graph, so saving it keeps them.
    struct SavedValuesTests {
        private let formatter = GraphFormatter()

        private func routes() -> WeightedGraph<String, UInt> {
            WeightedGraph(vertices: ["Island"]) {
                ("SF", "LA", 380)
                ("LA", "New \"York\"", 2_800)
                ("SF", "LA", 410)
            }
        }

        private func contents<Key, VertexValue, EdgeValue>(of graph: KeyedGraph<Key, VertexValue, EdgeValue>) -> [String] {
            graph.vertices().map { "\($0)" } + graph.edges().map { "\($0.source) > \($0.destination): \(graph[$0])" }
        }

        /// The file names an edge from one end only, so following it back takes `undirected()`.
        @Test func undirectedFilesAreFollowedBothWaysThroughAView() throws {
            let graphML = """
                <graphml><key id="d0" for="edge" attr.name="value" attr.type="int"/>
                <graph edgedefault="undirected"><node id="SF"/><node id="LA"/>
                <edge source="SF" target="LA"><data key="d0">380</data></edge></graph></graphml>
                """
            var fromDOT = WeightedGraph<String, UInt>()
            try formatter.read("graph { SF -- LA [value=380] }", using: .dot(), into: &fromDOT)
            var fromGraphML = WeightedGraph<String, UInt>()
            try formatter.read(graphML, using: .graphML(), into: &fromGraphML)
            for graph in [fromDOT, fromGraphML] {
                #expect(contents(of: graph) == ["SF", "LA", "SF > LA: 380"])
                #expect(graph.outDegree(of: "LA") == 0)
                #expect(graph.undirected().outDegree(of: "LA") == 1)
                let text = try formatter.string(from: graph.undirected(), using: .dot(directed: false))
                #expect(text.contains("SF -- LA"))
            }
        }

        // MARK: - Writing

        @Test func everyFormatWritesEdgeValues() throws {
            let json = try formatter.string(from: routes(), using: .json(prettyPrint: false))
            #expect(json.contains(#"{"source":"SF","target":"LA","value":380}"#))
            let dot = try formatter.string(from: routes(), using: .dot())
            #expect(dot.contains(#"SF -> LA [value="380"];"#))
            let graphML = try formatter.string(from: routes(), using: .graphML())
            #expect(graphML.contains(#"<key id="d0" for="edge" attr.name="value" attr.type="string"/>"#))
            #expect(graphML.contains(#"<data key="d0">380</data>"#))
        }

        @Test func everyFormatWritesVertexValues() throws {
            var stock = KeyedGraph<String, Int, NoValue>()
            stock["Hub"] = 12
            let json = try formatter.string(from: stock, using: .json(prettyPrint: false))
            #expect(json.contains(#"{"id":"Hub","value":12}"#))
            let dot = try formatter.string(from: stock, using: .dot())
            #expect(dot.contains(#"Hub [value="12"];"#))
            let graphML = try formatter.string(from: stock, using: .graphML())
            #expect(graphML.contains(#"<key id="d0" for="node" attr.name="value" attr.type="string"/>"#))
            #expect(graphML.contains(#"<data key="d0">12</data>"#))
        }

        @Test func graphsWithoutValuesKeepTheirOutput() throws {
            var keyed = KeyedGraph<String, NoValue, NoValue>()
            keyed.addVertex("A")
            keyed.addVertex("B")
            keyed.addEdge(from: "A", to: "B", value: NoValue())
            let inline = InlineGraph(edges: [("A", "B")])
            #expect(try formatter.string(from: keyed, using: .json()) == formatter.string(from: inline, using: .json()))
            #expect(try formatter.string(from: keyed, using: .dot()) == formatter.string(from: inline, using: .dot()))
            #expect(try formatter.string(from: keyed, using: .graphML()) == formatter.string(from: inline, using: .graphML()))
        }

        @Test func viewsWriteTheEdgeValuesOfTheirBase() throws {
            let dot = try formatter.string(from: routes().reversed(), using: .dot())
            #expect(dot.contains(#"LA -> SF [value="380"];"#))
        }

        @Test func requestedPropertiesAreWrittenBesideStoredValues() throws {
            let labeled = routes()
                .withEdgeProperty(for: Label.self) { edge, _ in "from \(edge.source)" }
                .withVertexProperty(for: Size.self) { vertex, _ in vertex.count }
            let json = try formatter.string(from: labeled, using: .json(prettyPrint: false), edgeProperties: [Label.self])
            #expect(json.contains(#"{"properties":{"Label":"from SF"},"source":"SF","target":"LA","value":380}"#))
            let dot = try formatter.string(from: labeled, using: .dot(), edgeProperties: [Label.self])
            #expect(dot.contains(#"SF -> LA [Label="from SF", value="380"];"#))
            let graphML = try formatter.string(from: labeled, using: .graphML(), edgeProperties: [Label.self])
            #expect(graphML.contains(#"<data key="d0">from SF</data>"#))
            #expect(graphML.contains(#"<data key="d1">380</data>"#))
        }

        @Test func graphMLReservesValueOnlyWhereTheGraphStoresOne() throws {
            enum Population: VertexProperty, SerializableProperty {
                static let defaultValue = 0
                static let name = "value"
            }
            let labeled = routes()
                .withEdgeProperty(for: Shadow.self) { _, _ in 0 }
                .withVertexProperty(for: Population.self) { _, _ in 12 }
            #expect(throws: SerializationError.self) {
                try formatter.format(labeled, using: .graphML(), edgeProperties: [Shadow.self])
            }
            let data = try formatter.format(labeled, using: .graphML(), vertexProperties: [Population.self])
            var restored = WeightedGraph<String, UInt>()
            try formatter.read(data, using: .graphML(), into: &restored)
            #expect(contents(of: restored) == contents(of: routes()))
        }

        @Test func dotRejectsAPropertyThatWouldHideTheStoredValue() throws {
            let shadowed = routes()
                .withEdgeProperty(for: Shadow.self) { _, _ in 0 }
                .withVertexProperty(for: Size.self) { _, _ in 0 }
            #expect(throws: SerializationError.self) {
                try formatter.string(from: shadowed, using: .dot(), edgeProperties: [Shadow.self])
            }
        }

        @Test func valuesThatJSONCannotHoldThrow() throws {
            let endless = WeightedGraph<String, Double> { ("A", "B", .infinity) }
            #expect(throws: SerializationError.self) { try formatter.string(from: endless, using: .json()) }
            let opaque = WeightedGraph<String, Opaque> { ("A", "B", Opaque()) }
            #expect(throws: SerializationError.self) { try formatter.string(from: opaque, using: .json()) }
        }

        // MARK: - Reading

        @Test func everyFormatRestoresAWeightedGraph() throws {
            let expected = contents(of: routes())
            var fromJSON = WeightedGraph<String, UInt>()
            try formatter.read(formatter.string(from: routes(), using: .json()), using: .json(), into: &fromJSON)
            #expect(contents(of: fromJSON) == expected)
            var fromDOT = WeightedGraph<String, UInt>()
            try formatter.read(formatter.string(from: routes(), using: .dot()), using: .dot(), into: &fromDOT)
            #expect(contents(of: fromDOT) == expected)
            var fromGraphML = WeightedGraph<String, UInt>()
            try formatter.read(formatter.string(from: routes(), using: .graphML()), using: .graphML(), into: &fromGraphML)
            #expect(contents(of: fromGraphML) == expected)
        }

        @Test func everyFormatRestoresVertexValuesAndNumericKeys() throws {
            var stock = KeyedGraph<Int, String, Double?>()
            stock[7] = "north <1>"
            stock[-3] = ""
            stock.addEdge(from: 7, to: -3, value: 0.1)
            stock.addEdge(from: -3, to: 7, value: nil)

            func check(_ restored: KeyedGraph<Int, String, Double?>) {
                #expect(contents(of: restored) == contents(of: stock))
                #expect(restored[7] == "north <1>")
                #expect(restored[-3]?.isEmpty == true)
            }
            var fromJSON = KeyedGraph<Int, String, Double?>()
            try formatter.read(formatter.format(stock, using: .json()), using: .json(), into: &fromJSON)
            check(fromJSON)
            var fromDOT = KeyedGraph<Int, String, Double?>()
            try formatter.read(formatter.format(stock, using: .dot()), using: .dot(), into: &fromDOT)
            check(fromDOT)
            var fromGraphML = KeyedGraph<Int, String, Double?>()
            try formatter.read(formatter.format(stock, using: .graphML()), using: .graphML(), into: &fromGraphML)
            check(fromGraphML)
        }

        @Test(arguments: ["\\", "\\\\", "a\\", "\\\"", "C:\\new", "\\\u{0301}", "", "line\nbreak"])
        func everyFormatRestoresKeysThatNeedEscaping(key: String) throws {
            let graph = WeightedGraph<String, Int> { (key, "end", 1) }
            var fromJSON = WeightedGraph<String, Int>()
            try formatter.read(formatter.string(from: graph, using: .json()), using: .json(), into: &fromJSON)
            #expect(fromJSON.vertices() == [key, "end"])
            var fromDOT = WeightedGraph<String, Int>()
            try formatter.read(formatter.string(from: graph, using: .dot()), using: .dot(), into: &fromDOT)
            #expect(fromDOT.vertices() == [key, "end"])
            var fromGraphML = WeightedGraph<String, Int>()
            try formatter.read(formatter.string(from: graph, using: .graphML()), using: .graphML(), into: &fromGraphML)
            #expect(fromGraphML.vertices() == [key, "end"])
        }

        @Test func jsonRestoresCodableValues() throws {
            var teams = KeyedGraph<String, Team, [Int]>()
            teams["Core"] = Team(name: "Core", size: 4)
            teams["App"] = Team(name: "App", size: 9)
            let edge = teams.addEdge(from: "App", to: "Core", value: [1, 2])
            var restored = KeyedGraph<String, Team, [Int]>()
            try formatter.read(formatter.string(from: teams, using: .json()), using: .json(), into: &restored)
            #expect(restored["Core"] == teams["Core"])
            #expect(restored["App"] == teams["App"])
            let original = try #require(edge)
            #expect(restored.edges().map { restored[$0] } == [teams[original]])
        }

        @Test func readingAddsToExistingContents() throws {
            var stock = KeyedGraph<String, Int, Int>()
            stock["A"] = 1
            stock["B"] = 2
            stock.addEdge(from: "A", to: "B", value: 10)
            try formatter.read(
                #"{"vertices":[{"id":"B","value":5},{"id":"C","value":6}],"edges":[{"source":"B","target":"C","value":20}]}"#,
                using: .json(),
                into: &stock
            )
            #expect(contents(of: stock) == ["A", "B", "C", "A > B: 10", "B > C: 20"])
            #expect(stock["B"] == 5)
        }

        @Test(arguments: [
            (#"{"vertices":[{"id":"1"},{"id":"2"}],"edges":[{"source":"1","target":"2"}]}"#, "edge from '1' to '2' has no value"),
            (#"{"vertices":[{"id":"1"},{"id":"x"}],"edges":[]}"#, "vertex id 'x' cannot be read as Int"),
            (#"{"vertices":[{"id":"7"},{"id":"07"}],"edges":[]}"#, "duplicate vertex id '07'"),
            (#"{"vertices":[{"id":"1"}],"edges":[{"source":"1","target":"2","value":1}]}"#, "unknown vertex id '2'"),
            (#"{"vertices":[{"id":"1"}],"edges":[{"source":"1","target":"1","value":"far"}]}"#, "cannot be read as Double"),
        ])
        func unreadableFilesLeaveTheGraphUnchanged(text: String, reason: String) {
            var graph = WeightedGraph<Int, Double> { (8, 9, 1.5) }
            let before = contents(of: graph)
            var message = ""
            do {
                try formatter.read(text, using: .json(), into: &graph)
            } catch {
                message = "\(error)"
            }
            #expect(message.contains(reason))
            #expect(contents(of: graph) == before)
        }

        @Test func graphMLRespectsDeclaredIdentifiersWhenReadingStoredValues() throws {
            let text = """
                <graphml>
                  <key id="value" for="all" attr.name="label"/>
                  <graph edgedefault="directed">
                    <node id="a"><data key="value">station</data></node>
                    <edge source="a" target="a"><data key="value">route</data></edge>
                  </graph>
                </graphml>
                """
            var optional = KeyedGraph<String, String?, String?>()
            try formatter.read(text, using: .graphML(), into: &optional)
            #expect(optional["a"] == .some(nil))
            #expect(optional.edges().map { optional[$0] } == [nil])

            var required = KeyedGraph<String, String, String>()
            required["original"] = "untouched"
            #expect(throws: SerializationError.self) {
                try formatter.read(text, using: .graphML(), into: &required)
            }
            #expect(required.vertices().elements == ["original"])
            #expect(required["original"] == "untouched")
            #expect(required.edgeCount == 0)
        }

        @Test func graphMLAcceptsRawValuesWhenNoKeyUsesThatIdentifier() throws {
            let text = """
                <graphml><graph edgedefault="directed">
                  <node id="a"><data key="value">station</data></node>
                  <edge source="a" target="a"><data key="value">route</data></edge>
                </graph></graphml>
                """
            var graph = KeyedGraph<String, String, String>()
            try formatter.read(text, using: .graphML(), into: &graph)
            #expect(graph["a"] == "station")
            #expect(graph.edges().map { graph[$0] } == ["route"])
        }

        @Test func graphMLPrefersTheDeclaredKeyThenTheRawValueThenTheDefault() throws {
            let text = """
                <graphml>
                  <key id="n" for="node" attr.name="value"/>
                  <key id="w" for="edge" attr.name="value"><default>7</default></key>
                  <graph edgedefault="directed">
                    <node id="a"><data key="value">station</data></node>
                    <node id="b"><data key="n"></data><data key="value">ignored</data></node>
                    <node id="c"/>
                    <edge source="a" target="b"><data key="value">2</data></edge>
                    <edge source="a" target="b"><data key="value">ignored</data><data key="w">4</data></edge>
                    <edge source="a" target="c"/>
                  </graph>
                </graphml>
                """
            var graph = KeyedGraph<String, String?, Int>()
            try formatter.read(text, using: .graphML(), into: &graph)
            #expect(graph["a"] == .some("station"))
            #expect(graph["b"] == .some(""))
            #expect(graph["c"] == .some(nil))
            #expect(graph.edges().map { graph[$0] } == [2, 4, 7])

            var properties = AdjacencyList()
            try formatter.read(text, using: .graphML(), into: &properties, edgeProperties: [Shadow.self])
            #expect(properties.edges().map { properties[$0][Shadow.self] } == [2, 4, 7])
        }

        @Test func graphMLDoesNotUseAnIdentifierDeclaredInAnotherDomainAsARawValue() throws {
            let text = """
                <graphml>
                  <key id="value" for="node" attr.name="label"/>
                  <key id="w" for="edge" attr.name="value"><default>7</default></key>
                  <graph edgedefault="directed">
                    <node id="a"/>
                    <edge source="a" target="a"><data key="value">2</data></edge>
                  </graph>
                </graphml>
                """
            var graph = WeightedGraph<String, Int>()
            try formatter.read(text, using: .graphML(), into: &graph)
            #expect(graph.edges().map { graph[$0] } == [7])
        }

        @Test func graphMLReadsKeysFromOtherTools() throws {
            let text = """
                <graphml><key id="w" for="edge" attr.name="value" attr.type="double"><default>1.0</default></key>
                <graph edgedefault="directed"><node id="A"/><node id="B"/>
                <edge source="A" target="B"><data key="w">2.5</data></edge><edge source="B" target="A"/></graph></graphml>
                """
            var graph = WeightedGraph<String, Double>()
            try formatter.read(text, using: .graphML(), into: &graph)
            #expect(contents(of: graph) == ["A", "B", "A > B: 2.5", "B > A: 1.0"])
        }
    }

    private enum Size: VertexProperty { static let defaultValue = 0 }
    private enum Label: EdgeProperty { static let defaultValue = "" }
    private enum Shadow: EdgeProperty, SerializableProperty {
        static let defaultValue = 0
        static let name = "value"
    }
#endif
