#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Graphs
    import PropertyBased
    import Testing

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
        static let pieces = [
            "a", "b7", " ", "\"", "\\", ";", "-", ">", "->", "--", "{", "}", "[", "]", "=", ",", "<", "&", "'",
            "\n", "\t", "é", "🙂", "node", "graph", "edge", "strict", "//", "#", "/*", ":",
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
            for character in line {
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
#endif
