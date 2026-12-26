#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import PropertyBased
    import Testing
    #if canImport(FoundationXML)
        import FoundationXML
    #endif

    /// Writing a graph, reading it back and writing it again must reproduce the first output.
    @Suite(.replaySeed)
    struct SerializationProperties {

        @Test func structuralRoundTripsReproduceTheirOutput() async throws {
            await propertyCheck(count: iterations, input: GraphGen.graph()) { spec in
                let graph = Built(spec).graph
                roundTrip("JSON", graph, spec, write: .json(prettyPrint: true, includeMetadata: true), read: .json())
                roundTrip("GraphML", graph, spec, write: .graphML(directed: true, includeSchema: true), read: .graphML())
                roundTrip("DOT", graph, spec, write: .dot(directed: true, graphName: "G"), read: .dot())
            }
        }

        /// `InlineGraph` vertex names are the identifiers every format writes. Names that need quoting
        /// or escaping must read back as the same graph.
        @Test func vertexNamesSurviveRoundTrips() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(parallel: false), NameGen.names) { spec, names in
                var graph = InlineGraph<String, SimpleEdge<String>>()
                for name in names.prefix(spec.vertexCount) { _ = graph.addVertex(name) }
                for arc in spec.arcs { _ = graph.addEdge(from: names[arc.source], to: names[arc.target]) }
                let named = NamedGraph(spec: spec, names: Array(names.prefix(spec.vertexCount)), graph: graph)
                named.roundTrip("JSON", write: .json(prettyPrint: true), ".json(prettyPrint: true)", read: .json(), ".json()")
                named.roundTrip("GraphML", write: .graphML(directed: true), ".graphML(directed: true)", read: .graphML(), ".graphML()")
                named.roundTrip("DOT", write: .dot(directed: true), ".dot(directed: true)", read: .dot(), ".dot()")
            }
        }

        /// The DOT reader documents that it ignores comments. Comments of every DOT style placed
        /// between and inside the writer's statements must not change the graph it reads.
        @Test func dotReaderIgnoresComments() async {
            let picks = Gen.int(in: 0 ... DOTComments.styles.count).array(of: 0 ... 20)
            await propertyCheck(count: iterations, input: GraphGen.graph(parallel: false), NameGen.names, picks) { spec, names, picks in
                var graph = InlineGraph<String, SimpleEdge<String>>()
                for name in names.prefix(spec.vertexCount) { _ = graph.addVertex(name) }
                for arc in spec.arcs { _ = graph.addEdge(from: names[arc.source], to: names[arc.target]) }
                let named = NamedGraph(spec: spec, names: Array(names.prefix(spec.vertexCount)), graph: graph)
                named.roundTrip(
                    "DOT",
                    write: .dot(directed: true),
                    ".dot(directed: true)",
                    read: .dot(),
                    ".dot()",
                    editing: ("text with comments", { DOTComments.insert(picks, into: $0) })
                )
            }
        }

        /// The reader documents that attributes, ports, subgraphs and default `graph`, `node` and `edge` statements
        /// leave nothing in the graph. Graphviz allows blocks without a space before `[`, keywords in any letter case,
        /// `;` or `,` between attributes, and no semicolon after a statement.
        @Test func dotReaderIgnoresAttributesAndDefaultStatements() async {
            let picks = Gen.int(in: 0 ... DOTDecorations.count).array(of: 0 ... 20)
            await propertyCheck(count: iterations, input: GraphGen.graph(parallel: false), NameGen.names, picks) { spec, names, picks in
                var graph = InlineGraph<String, SimpleEdge<String>>()
                for name in names.prefix(spec.vertexCount) { _ = graph.addVertex(name) }
                for arc in spec.arcs { _ = graph.addEdge(from: names[arc.source], to: names[arc.target]) }
                let named = NamedGraph(spec: spec, names: Array(names.prefix(spec.vertexCount)), graph: graph)
                named.roundTrip(
                    "DOT",
                    write: .dot(directed: true),
                    ".dot(directed: true)",
                    read: .dot(),
                    ".dot()",
                    editing: ("text with attributes and default statements", { DOTDecorations.insert(picks, into: $0) })
                )
            }
        }

        private func roundTrip<W: SerializationFormat, R: DeserializationFormat>(
            _ name: String,
            _ graph: AdjacencyList,
            _ spec: GraphSpec,
            write: W,
            read: R
        ) where W.G == AdjacencyList, R.G == AdjacencyList {
            let formatter = GraphFormatter()
            do {
                let text = try formatter.string(from: graph, using: write)
                var restored = AdjacencyList()
                try formatter.read(text, using: read, into: &restored)
                #expect(restored.vertexCount == spec.vertexCount, "\(name) vertex count")
                #expect(restored.edgeCount == spec.arcs.count, "\(name) edge count")
                let again = try formatter.string(from: restored, using: write)
                #expect(again == text, "\(name) output changes after a round trip")
            } catch {
                Issue.record("\(name) round trip threw \(error)")
            }
        }
    }

    /// Vertex names built from pieces that DOT, GraphML or JSON must quote or escape.
    enum NameGen {
        static let pieces =
            [
                "a", "b7", " ", "\"", "\\", ";", "-", ">", "->", "--", "{", "}", "[", "]", "=", ",", "<", "&", "'",
                "\n", "\t", "é", "🙂", "node", "graph", "edge", "strict", "//", "#", "/*", ":",
                // These scalars can join a neighboring quote, backslash or newline in a single Swift Character.
                "\u{0301}", "\u{0600}", "\u{200D}", "\u{FE0F}", "\r\n",
                "\u{FEFF}",
            ]

        /// Seven distinct names, one per possible vertex. A repeated name gets primes until it is new.
        static var names: Generator<[String], some SendableSequenceType> {
            Gen.int(in: 0 ... pieces.count - 1).array(of: 0 ... 3).array(of: GraphGen.maximumVertices)
                .map { raw in
                    var seen = Set<String>()
                    return raw.map { picks in
                        var name = picks.map { pieces[$0] }.joined()
                        while !seen.insert(name).inserted { name += "'" }
                        return name
                    }
                }
        }
    }

    /// Comments in every style DOT allows, placed around and inside the writer's statements.
    enum DOTComments {
        /// Ways to comment one statement line. Each comment holds DOT syntax that must stay inert.
        static let styles: [@Sendable (String) -> String] = [
            { "  // note; a -> b {\n" + $0 },
            { "# 1 \"file.gv\"; x -> y\n" + $0 },
            { "  /* \"quoted; */\n" + $0 },
            { $0 + " // tail \"x" },
            { "  /* a\n  -> b; } */\n" + $0 },
            { line in
                let start = line.firstIndex { $0 != " " } ?? line.endIndex
                return line[..<start] + "/* c; */ " + line[start...]
            },
        ]

        /// Line `i` after the header gets style `picks[i] - 1`, or none when the pick is 0 or missing.
        /// Lines that start or end inside a quoted name, which may hold a line break, get none.
        static func insert(_ picks: [Int], into dot: String) -> String {
            var lines = dot.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            var inQuotes = false
            for index in lines.indices {
                let startsOutside = !inQuotes
                inQuotes = quoted(after: lines[index], from: inQuotes)
                let pick = index > 0 && index - 1 < picks.count ? picks[index - 1] : 0
                if pick > 0 && startsOutside && !inQuotes { lines[index] = styles[pick - 1](lines[index]) }
            }
            return lines.joined(separator: "\n")
        }

        /// Whether `line` ends inside a quoted string, given whether it starts inside one.
        static func quoted(after line: String, from inQuotes: Bool) -> Bool {
            var inQuotes = inQuotes
            var escaped = false
            for character in line.unicodeScalars {
                if escaped {
                    escaped = false
                } else if inQuotes && character == "\\" {
                    escaped = true
                } else if character == "\"" {
                    inQuotes.toggle()
                }
            }
            return inQuotes
        }
    }

    /// Graphviz syntax that does not change the vertices and edges of the statements around it.
    enum DOTDecorations {
        /// What can replace a statement's closing semicolon: attribute blocks, a port, or nothing.
        static let blocks = [
            " [label=\"x -> y; z\"];", "[shape=box];", " [color=red; style=dashed];", " [weight=3, label=\"[a]\"];",
            "", " [label=x]", ":out:ne;", " : \"a -> b\"", " [label=<a -- <b>b;</b> ]>];",
        ]

        /// Subgraphs that can hold a statement.
        static let subgraphs = ["  {", "  subgraph cluster_0 { label=\"x -> y\"", "  SUBGRAPH \"}\" { node [color=red]"]

        /// Statements inserted as lines of their own.
        static let statements = [
            "  node[shape=box];", "  NODE [color=\"red; -> x\"];", "  edge\t[style=dashed];", "  Graph [rankdir=LR];",
            "  node [shape=box; color=red];", "  node [shape=box]", "  rankdir=LR", "  label = \"x -> y\";", "  subgraph s {}", "  { rank=same }",
        ]

        static var count: Int { blocks.count + subgraphs.count + statements.count }

        /// Line `i` after the header gets decoration `picks[i] - 1`, or none when the pick is 0 or missing.
        /// Blocks and subgraphs go only on statements that end in a semicolon outside quotes.
        static func insert(_ picks: [Int], into dot: String) -> String {
            var lines = dot.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            var inQuotes = false
            var result: [String] = []
            for index in lines.indices {
                let startsOutside = !inQuotes
                inQuotes = DOTComments.quoted(after: lines[index], from: inQuotes)
                let pick = index > 0 && index - 1 < picks.count ? picks[index - 1] - 1 : -1
                let isStatement = startsOutside && !inQuotes && lines[index].hasSuffix(";")
                if pick >= blocks.count + subgraphs.count && startsOutside {
                    result.append(statements[pick - blocks.count - subgraphs.count])
                } else if pick >= blocks.count && pick < blocks.count + subgraphs.count && isStatement {
                    lines[index] = "\(subgraphs[pick - blocks.count])\n\(lines[index]) }"
                } else if pick >= 0 && pick < blocks.count && isStatement {
                    lines[index] = String(lines[index].dropLast()) + blocks[pick]
                }
                result.append(lines[index])
            }
            return result.joined(separator: "\n")
        }
    }

    /// An `InlineGraph` whose vertex `i` is named `names[i]`, with the spec it came from.
    struct NamedGraph {
        let spec: GraphSpec
        let names: [String]
        let graph: InlineGraph<String, SimpleEdge<String>>

        /// Edges as sorted `[source, target]` index pairs.
        var expectedEdges: [[Int]] { spec.arcs.map { [$0.source, $0.target] }.sorted { $0.lexicographicallyPrecedes($1) } }

        func roundTrip<W: SerializationFormat, R: DeserializationFormat>(
            _ format: String,
            write: W,
            _ writeSwift: String,
            read: R,
            _ readSwift: String,
            editing edit: (description: String, apply: (String) -> String)? = nil,
            sourceLocation: SourceLocation = #_sourceLocation
        ) where W.G == InlineGraph<String, SimpleEdge<String>>, R.G == AdjacencyList {
            let formatter = GraphFormatter()
            var holds = false
            var actual: String
            var restoredCounts = "nothing"
            var text = ""
            do {
                text = try formatter.string(from: graph, using: write)
                if let edit { text = edit.apply(text) }
                var restored = AdjacencyList()
                try formatter.read(text, using: read, into: &restored)
                let position = Dictionary(uniqueKeysWithValues: restored.vertices().enumerated().map { ($1, $0) })
                let edges = restored.edges()
                    .map { [position[restored.source(of: $0)!]!, position[restored.destination(of: $0)!]!] }
                    .sorted { $0.lexicographicallyPrecedes($1) }
                holds = restored.vertexCount == spec.vertexCount && edges == expectedEdges
                actual = Self.describe(vertexCount: restored.vertexCount, edges)
                restoredCounts = "[\(restored.vertexCount), \(restored.edgeCount)]"
            } catch {
                actual = "threw \(error)"
            }
            let literals = names.map(swiftLiteral).joined(separator: ", ")
            let written = edit == nil ? "try GraphFormatter().string(from: graph, using: \(writeSwift))" : swiftLiteral(text)
            let change = edit.map { "reading \($0.description)" } ?? "round trip"
            verify(
                holds,
                else: Counterexample(
                    summary: "\(format) \(change) changed a graph with named vertices (actual: \(restoredCounts) vertices and edges)",
                    representation: "InlineGraph<String, SimpleEdge<String>>",
                    call: "[restored.vertexCount, restored.edgeCount]",
                    spec: spec,
                    expected: Self.describe(vertexCount: spec.vertexCount, expectedEdges),
                    actual: actual,
                    assertion: "result == [\(spec.vertexCount), \(spec.arcs.count)]",
                    input: "vertices [\(literals)]; " + Self.describe(vertexCount: spec.vertexCount, expectedEdges),
                    setup: ["var graph = InlineGraph<String, SimpleEdge<String>>()", "let v = [\(literals)].map { graph.addVertex($0) }"]
                        + spec.arcs.map { "graph.addEdge(from: v[\($0.source)], to: v[\($0.target)])" },
                    steps: [
                        "let text = \(written)",
                        "var restored = AdjacencyList()",
                        "try GraphFormatter().read(text, using: \(readSwift), into: &restored)",
                    ]
                ),
                sourceLocation: sourceLocation
            )
        }

        static func describe(vertexCount: Int, _ edges: [[Int]]) -> String {
            "\(vertexCount) vertices; edges " + (edges.isEmpty ? "none" : edges.map { "\($0[0])→\($0[1])" }.joined(separator: ", "))
        }
    }
    // MARK: - Property values

    /// Named like the properties in Tests/GraphsTests, so reported regression tests compile there.
    enum Label: VertexProperty, EdgeProperty, SerializableProperty {
        static let defaultValue = ""
    }

    enum Weight: VertexProperty, EdgeProperty, SerializableProperty {
        static let defaultValue = 1.0
    }

    extension VertexProperties {
        var label: String {
            get { self[Label.self] }
            set { self[Label.self] = newValue }
        }

        var weight: Double {
            get { self[Weight.self] }
            set { self[Weight.self] = newValue }
        }
    }

    extension EdgeProperties {
        var label: String {
            get { self[Label.self] }
            set { self[Label.self] = newValue }
        }

        var weight: Double {
            get { self[Weight.self] }
            set { self[Weight.self] = newValue }
        }
    }

    @Suite(.replaySeed)
    struct PropertyValueProperties {
        /// Extreme numbers, then small integers. NaN and the infinities come up for about one vertex in thirteen.
        static let numbers: [Double] = [
            .nan, .infinity, -.infinity, -0.0, 0.1, -1.5, 1e300, -1e-300, .leastNonzeroMagnitude, .greatestFiniteMagnitude, 123_456_789.125,
        ]

        /// Read the actual stored values back through the public graph API, including empty
        /// strings, escaped separators, combining marks and parallel edges with different weights.
        @Test func graphReadersRestoreGeneratedProperties() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(), NameGen.names) { spec, labels in
                let weights = spec.vertices.map { Double($0) - 0.5 }
                let input = ValuedGraph(spec: spec, labels: labels, weights: weights)
                input.roundTrip(DOTFormat<AdjacencyList>())
                input.roundTrip(GraphMLFormat<AdjacencyList>())
                input.roundTrip(JSONFormat<AdjacencyList>())
            }
        }

        /// Keys, vertex values and edge values must read back unchanged, including isolated vertices,
        /// loops and parallel edges with different values. JSON has no infinite numbers, so every number is finite.
        @Test func keyedGraphsRestoreTheirStoredValues() async {
            let finite = Self.numbers.filter(\.isFinite)
            await propertyCheck(count: iterations, input: GraphGen.graph(), NameGen.names) { spec, names in
                var graph = KeyedGraph<String, String, Double>()
                for vertex in spec.vertices { graph[names[vertex]] = names[names.count - 1 - vertex] }
                for (index, arc) in spec.arcs.enumerated() {
                    graph.addEdge(from: names[arc.source], to: names[arc.target], value: finite[index % finite.count])
                }
                checkStoredValues(of: graph, format: JSONFormat())
                checkStoredValues(of: graph, format: GraphMLFormat())
                checkStoredValues(of: graph, format: DOTFormat())
            }
        }

        private func checkStoredValues<F: KeyedDeserializationFormat>(
            of graph: KeyedGraph<String, String, Double>,
            format: F
        ) where F.G == KeyedGraph<String, String, Double> {
            func names(_ graph: KeyedGraph<String, String, Double>) -> [[String]] {
                graph.vertices().map { [$0, graph[$0] ?? "missing"] } + graph.edges().map { [$0.source, $0.destination] }
            }
            // Compare numbers rather than text, because JSON reads -0.0 as 0.
            func weights(_ graph: KeyedGraph<String, String, Double>) -> [Double] { graph.edges().map { graph[$0] } }
            do {
                let text = try GraphFormatter().string(from: graph, using: format)
                var restored = KeyedGraph<String, String, Double>()
                try GraphFormatter().read(text, using: format, into: &restored)
                let sameNames = names(restored) == names(graph)
                #expect(sameNames, "\(F.self) reads \(text)")
                let sameWeights = weights(restored) == weights(graph)
                #expect(sameWeights, "\(F.self) reads \(text)")
            } catch {
                Issue.record("\(F.self) round trip threw \(error)")
            }
        }

        /// Vertex labels with DOT and XML syntax and vertex weights with extreme values must read back
        /// unchanged from JSON and GraphML, or the write must throw a `SerializationError`.
        /// Vertices list `Label` then `Weight`, edges the reverse, so mixed-up keys show.
        @Test func propertyValuesSurviveJSONAndGraphML() async {
            let picks = Gen.int(in: 0 ... 39).array(of: GraphGen.maximumVertices)
            await propertyCheck(count: iterations, input: GraphGen.graph(), NameGen.names, picks) { spec, names, picks in
                let numbers = picks.map { $0 < Self.numbers.count ? Self.numbers[$0] : Double($0) }
                // This test uses XMLParser directly as its independent reader. Apple drops a
                // leading U+FEFF there. The round trips through GraphFormatter above include it.
                #if canImport(Darwin)
                    let names = names.map { $0.replacingOccurrences(of: "\u{FEFF}", with: "x", options: .literal) }
                #endif
                let valued = ValuedGraph(spec: spec, labels: names, weights: numbers)
                valued.check("JSON", write: ".json(prettyPrint: false)") {
                    try GraphFormatter().string(from: $0, using: .json(prettyPrint: false), vertexProperties: $1, edgeProperties: $2)
                } read: {
                    ValuedGraph.jsonValues($0)
                }
                valued.check("GraphML", write: ".graphML()") {
                    try GraphFormatter().string(from: $0, using: .graphML(), vertexProperties: $1, edgeProperties: $2)
                } read: {
                    GraphMLValues.read($0)
                }
            }
        }
    }

    /// Label and weight of every vertex and edge, in the graph's order.
    struct Values: Equatable {
        var vertexLabels: [String]
        var vertexWeights: [Double]
        var edgeLabels: [String]
        var edgeWeights: [Double]

        static func == (lhs: Values, rhs: Values) -> Bool {
            func same(_ a: [Double], _ b: [Double]) -> Bool {
                a.count == b.count && zip(a, b).allSatisfy { $0 == $1 || ($0.isNaN && $1.isNaN) }
            }
            return lhs.vertexLabels == rhs.vertexLabels && lhs.edgeLabels == rhs.edgeLabels
                && same(lhs.vertexWeights, rhs.vertexWeights) && same(lhs.edgeWeights, rhs.edgeWeights)
        }

        var summary: String {
            let vertices = zip(vertexLabels, vertexWeights).map { "(\(swiftLiteral($0)), \($1))" }.joined(separator: ", ")
            let edges = zip(edgeLabels, edgeWeights).map { "(\(swiftLiteral($0)), \($1))" }.joined(separator: ", ")
            return "vertices [\(vertices)]; edges [\(edges)]"
        }
    }

    /// An `AdjacencyList` whose vertex `i` has label `labels[i]` and weight `weights[i]`. Edge `j`
    /// takes its target's label and its spec weight.
    struct ValuedGraph {
        let spec: GraphSpec
        let labels: [String]
        let weights: [Double]
        let graph: AdjacencyList

        init(spec: GraphSpec, labels: [String], weights: [Double]) {
            self.spec = spec
            self.labels = Array(labels.prefix(spec.vertexCount))
            self.weights = Array(weights.prefix(spec.vertexCount))
            var graph = AdjacencyList()
            let v = spec.vertices.map { i in
                graph.addVertex {
                    $0.label = labels[i]
                    $0.weight = weights[i]
                }
            }
            for arc in spec.arcs {
                graph.addEdge(from: v[arc.source], to: v[arc.target]) {
                    $0.label = labels[arc.target]
                    $0.weight = Double(arc.weight)
                }
            }
            self.graph = graph
        }

        var expected: Values {
            Values(
                vertexLabels: labels,
                vertexWeights: weights,
                edgeLabels: spec.arcs.map { labels[$0.target] },
                edgeWeights: spec.arcs.map { Double($0.weight) }
            )
        }

        func roundTrip<F: PropertySerializationFormat & PropertyDeserializationFormat>(_ format: F) where F.G == AdjacencyList {
            let formatter = GraphFormatter()
            let properties: [any GraphProperty.Type] = [Label.self, Weight.self]
            do {
                let text = try formatter.string(from: graph, using: format, vertexProperties: properties, edgeProperties: properties)
                var restored = AdjacencyList()
                try formatter.read(text, using: format, into: &restored, vertexProperties: properties, edgeProperties: properties)
                let actual = Values(
                    vertexLabels: restored.vertices().map { restored[$0].label },
                    vertexWeights: restored.vertices().map { restored[$0].weight },
                    edgeLabels: restored.edges().map { restored[$0].label },
                    edgeWeights: restored.edges().map { restored[$0].weight }
                )
                #expect(actual == expected, "\(F.self) restored properties")
            } catch {
                Issue.record("\(F.self) round trip threw \(error)")
            }
        }

        func check(
            _ format: String,
            write writeSwift: String,
            sourceLocation: SourceLocation = #_sourceLocation,
            _ write: (AdjacencyList, [any GraphProperty.Type], [any GraphProperty.Type]) throws -> String,
            read: (String) -> Result<Values, ReadProblem>
        ) {
            let representable = format == "JSON" ? weights.allSatisfy(\.isFinite) : true
            var holds = false
            var actual: String
            do {
                let text = try write(graph, [Label.self, Weight.self], [Weight.self, Label.self])
                switch read(text) {
                    case .success(let values):
                        holds = representable && values == expected
                        actual = values.summary
                    case .failure(let problem):
                        actual = "output a reader rejects: \(problem)"
                }
            } catch let error as SerializationError {
                holds = !representable
                actual = "threw \(error)"
            } catch {
                actual = "threw \(error)"
            }
            let vertexLines = spec.vertices.map { i in
                "v.append(graph.addVertex { $0.label = \(swiftLiteral(labels[i])); $0.weight = \(Self.swiftNumber(weights[i])) })"
            }
            let edgeLines = spec.arcs.map {
                "graph.addEdge(from: v[\($0.source)], to: v[\($0.target)]) { $0.label = \(swiftLiteral(labels[$0.target])); $0.weight = \($0.weight) }"
            }
            verify(
                holds,
                else: Counterexample(
                    summary: "\(format) changed property values" + (representable ? "" : " instead of throwing"),
                    call: "try GraphFormatter().string(from: graph, using: \(writeSwift), "
                        + "vertexProperties: [Label.self, Weight.self], edgeProperties: [Weight.self, Label.self])",
                    spec: spec,
                    expected: representable ? expected.summary : "a SerializationError, since JSON has no NaN or infinity",
                    actual: actual,
                    input: expected.summary,
                    setup: ["var graph = AdjacencyList()", "var v: [AdjacencyList.VertexDescriptor] = []"] + vertexLines + edgeLines
                ),
                sourceLocation: sourceLocation
            )
        }

        static func swiftNumber(_ value: Double) -> String {
            if value.isNaN { return ".nan" }
            if value.isInfinite { return value < 0 ? "-.infinity" : ".infinity" }
            return "\(value)"
        }

        /// Labels and weights from JSON, as Foundation's decoder reads them.
        /// `JSONSerialization` would drop a byte order mark at the start of a label.
        static func jsonValues(_ text: String) -> Result<Values, ReadProblem> {
            struct File: Decodable {
                struct Element: Decodable { var properties: Properties }
                struct Properties: Decodable {
                    var label: String
                    var weight: Double
                    enum CodingKeys: String, CodingKey {
                        case label = "Label"
                        case weight = "Weight"
                    }
                }
                var vertices: [Element]
                var edges: [Element]
            }
            do {
                let file = try JSONDecoder().decode(File.self, from: Data(text.utf8))
                let (vertices, edges) = (file.vertices.map(\.properties), file.edges.map(\.properties))
                return .success(
                    Values(
                        vertexLabels: vertices.map(\.label),
                        vertexWeights: vertices.map(\.weight),
                        edgeLabels: edges.map(\.label),
                        edgeWeights: edges.map(\.weight)
                    )
                )
            } catch {
                return .failure(ReadProblem("\(error)"))
            }
        }
    }

    /// Why a reader rejected written output.
    struct ReadProblem: Error, CustomStringConvertible {
        let description: String
        init(_ description: String) { self.description = description }
    }

    /// Labels and weights from GraphML, resolving each `data` element through its `key` the way
    /// GraphML readers do: by key id, so that a repeated id names the last key declared with it.
    final class GraphMLValues: NSObject, XMLParserDelegate {
        private var keys: [String: (domain: String, name: String)] = [:]
        private var elements: [(kind: String, data: [String: String])] = []
        private var dataKey: String?
        private var text = ""
        private var problem: ReadProblem?

        static func read(_ xml: String) -> Result<Values, ReadProblem> {
            let parser = XMLParser(data: Data(xml.utf8))
            let reader = GraphMLValues()
            parser.delegate = reader
            guard parser.parse() else { return .failure(ReadProblem("XML parser error \(parser.parserError.map { "\($0)" } ?? "")")) }
            if let problem = reader.problem { return .failure(problem) }
            func values(_ kind: String) -> Result<([String], [Double]), ReadProblem> {
                var labels: [String] = []
                var weights: [Double] = []
                for (index, element) in reader.elements.filter({ $0.kind == kind }).enumerated() {
                    guard let label = element.data["Label"], let weight = element.data["Weight"].flatMap(Double.init) else {
                        return .failure(ReadProblem("\(kind) \(index) lacks a Label or a numeric Weight: \(element.data)"))
                    }
                    labels.append(label)
                    weights.append(weight)
                }
                return .success((labels, weights))
            }
            return values("node").flatMap { vertexValues in
                values("edge").map { edgeValues in
                    Values(vertexLabels: vertexValues.0, vertexWeights: vertexValues.1, edgeLabels: edgeValues.0, edgeWeights: edgeValues.1)
                }
            }
        }

        func parser(
            _ parser: XMLParser,
            didStartElement elementName: String,
            namespaceURI: String?,
            qualifiedName qName: String?,
            attributes: [String: String] = [:]
        ) {
            switch elementName {
                case "key":
                    let id = attributes["id"] ?? ""
                    if let earlier = keys[id] {
                        let later = "\(attributes["for"] ?? "") \(attributes["attr.name"] ?? "")"
                        problem = problem ?? ReadProblem("key id \(id) declared for both \(earlier.domain) \(earlier.name) and \(later)")
                    }
                    keys[id] = (attributes["for"] ?? "", attributes["attr.name"] ?? "")
                case "node", "edge": elements.append((elementName, [:]))
                case "data":
                    dataKey = attributes["key"]
                    text = ""
                default: break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            text += string
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            guard elementName == "data", let dataKey, !elements.isEmpty else { return }
            // A data element whose key is missing or declared for the other kind of element cannot be read.
            guard let key = keys[dataKey], key.domain == elements[elements.count - 1].kind else {
                let named = keys[dataKey].map { "\($0.domain) \($0.name)" } ?? "no key"
                problem = problem ?? ReadProblem("data key \(dataKey) in a \(elements[elements.count - 1].kind) names \(named)")
                return
            }
            elements[elements.count - 1].data[key.name] = text
            self.dataKey = nil
        }
    }
#endif
