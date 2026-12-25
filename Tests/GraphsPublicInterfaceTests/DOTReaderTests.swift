#if !GRAPHS_USES_TRAITS || GRAPHS_SERIALIZATION
    import Foundation
    import Graphs
    import Testing

    private enum Title: VertexProperty, SerializableProperty {
        static let defaultValue = ""
        static let name = "title"
    }

    private enum Color: VertexProperty, SerializableProperty {
        static let defaultValue = "none"
        static let name = "color"
    }

    private enum Label: EdgeProperty, SerializableProperty {
        static let defaultValue = ""
        static let name = "label"
    }

    /// Reads DOT files as other tools write them, following https://graphviz.org/doc/info/lang.html.
    struct DOTReaderTests {
        /// What a DOT text describes, with vertices and edges as sorted text.
        private struct Contents: Equatable {
            var vertices: [String]
            var edges: [String]
        }

        /// Reads `dot` and tells the vertices in `names` apart by a title added at the end of the text.
        /// Any other vertex is listed as "?".
        private func contents(of dot: String, names: [String]) throws -> Contents {
            let end = try #require(dot.lastIndex(of: "}"))
            let titles = names.map { "\"\($0)\" [title=\"\($0)\"];" }.joined(separator: "\n")
            var graph = AdjacencyList()
            try GraphFormatter().read(
                "\(dot[..<end])\n;\(titles)\n}",
                using: .dot(),
                into: &graph,
                vertexProperties: [Title.self, Color.self],
                edgeProperties: [Label.self]
            )
            func title(_ vertex: OrderedVertexStorage.Vertex?) -> String {
                guard let vertex, !graph[vertex][Title.self].isEmpty else { return "?" }
                return graph[vertex][Title.self]
            }
            let vertices = graph.vertices().map { vertex in
                graph[vertex][Color.self] == "none" ? title(vertex) : "\(title(vertex)) \(graph[vertex][Color.self])"
            }
            let edges = graph.edges().map { edge in
                let label = graph[edge][Label.self]
                return "\(title(graph.source(of: edge)))>\(title(graph.destination(of: edge)))" + (label.isEmpty ? "" : " \(label)")
            }
            return Contents(vertices: vertices.sorted(), edges: edges.sorted())
        }

        private func expect(
            _ dot: String,
            vertices: [String],
            edges: [String],
            sourceLocation: SourceLocation = #_sourceLocation
        ) throws {
            let names = vertices.map { String($0.prefix { $0 != " " }) }
            let contents = try contents(of: dot, names: names)
            #expect(contents == Contents(vertices: vertices, edges: edges), sourceLocation: sourceLocation)
        }

        @Test func statementsNeedNoSemicolons() throws {
            try expect("digraph {\n  a -> b\n  b -> c\n  d\n  e f\n}", vertices: ["a", "b", "c", "d", "e", "f"], edges: ["a>b", "b>c"])
            try expect("digraph { a [label=x] b -> a [label=y] a -> c }", vertices: ["a", "b", "c"], edges: ["a>c", "b>a y"])
        }

        /// The form that `swift package show-dependencies --format dot` writes.
        @Test func defaultsNeedNoSemicolonEither() throws {
            try expect(
                """
                digraph DependenciesGraph {
                node [shape = box]
                "/src/app" [label="app\\n/src/app\\nunspecified"]
                "https://example.com/a.git" [label="a\\nhttps://example.com/a.git\\n1.2.1"]
                "/src/app" -> "https://example.com/a.git"
                }
                """,
                vertices: ["/src/app", "https://example.com/a.git"],
                edges: ["/src/app>https://example.com/a.git"]
            )
        }

        @Test(arguments: [
            "digraph{rankdir=LR}",
            "strict graph name{rankdir=LR;}",
            "digraph{subgraph cluster_0{rank=same}}",
            "graph{{rank=same}}",
        ])
        func aBareAssignmentCanEndAtAClosingBrace(dot: String) throws {
            var graph = AdjacencyList()
            try GraphFormatter().read(dot, using: .dot(), into: &graph)
            #expect(graph.edgeCount == 0)
            #expect(graph.vertexCount == 0)
        }

        @Test(arguments: [
            "\nnonsense { a -> b }",
            "\nstrict strict digraph { }",
            "\ndigraph name extra { }",
            "digraph {\n a -- b }",
            "digraph {\r a -- b }",
            "digraph {\r\n a -- b }",
            "graph {\n a -- {b c} -> d }",
            "strict graph {\n a -> b }",
        ])
        func refusesInvalidHeadersAndMismatchedEdgeOperatorsOnTheirLine(dot: String) {
            var graph = AdjacencyList()
            do {
                try GraphFormatter().read(dot, using: .dot(), into: &graph)
                Issue.record("Expected to reject \(dot)")
            } catch {
                #expect("\(error)".contains("line 2"), "\(error)")
            }
        }

        @Test func graphAttributesAreNotVertices() throws {
            try expect(
                "digraph { rankdir=LR\n label = \"a -> b\"; ratio=.5 a -> b }",
                vertices: ["a", "b"],
                edges: ["a>b"]
            )
        }

        @Test func subgraphsHoldStatementsOfTheWholeGraph() throws {
            try expect(
                """
                digraph {
                  subgraph cluster_0 { label="first"; a -> b; subgraph { c } }
                  SUBGRAPH "cluster 1" { d -> a }
                  { rank=same; b; d }
                  b -> c;
                }
                """,
                vertices: ["a", "b", "c", "d"],
                edges: ["a>b", "b>c", "d>a"]
            )
        }

        @Test func anEdgeToASubgraphReachesEveryVertexInIt() throws {
            try expect("digraph { a -> {b c} }", vertices: ["a", "b", "c"], edges: ["a>b", "a>c"])
            try expect(
                "digraph { {a b} -> subgraph s {c; {d}} -> e [label=x] }",
                vertices: ["a", "b", "c", "d", "e"],
                edges: ["a>c x", "a>d x", "b>c x", "b>d x", "c>e x", "d>e x"]
            )
            try expect("graph { a -- {b -- c} }", vertices: ["a", "b", "c"], edges: ["a>b", "a>c", "b>c"])
            try expect("digraph { a -> {} }", vertices: ["a"], edges: [])
        }

        @Test func aSubgraphNameStandsForAllItsParts() throws {
            try expect(
                "digraph { subgraph s {a} subgraph s {b} c -> subgraph s {} }",
                vertices: ["a", "b", "c"],
                edges: ["c>a", "c>b"]
            )
        }

        /// Both sides name the same subgraph, so each stands for everything the statement puts in it.
        @Test func aSubgraphOnBothSidesOfAnEdgeConnectsAllItsParts() throws {
            try expect(
                "digraph { subgraph s {a} -> subgraph s {b} }",
                vertices: ["a", "b"],
                edges: ["a>a", "a>b", "b>a", "b>b"]
            )
            try expect(
                "digraph { subgraph s {a} -> c -> subgraph s {b} }",
                vertices: ["a", "b", "c"],
                edges: ["a>c", "b>c", "c>a", "c>b"]
            )
        }

        @Test func aSubgraphNameBelongsToTheSubgraphAroundIt() throws {
            try expect(
                """
                digraph {
                  subgraph p { subgraph s { node [color=red] edge [label=x] a -> b } }
                  subgraph q { subgraph s { c -> d } -> e }
                  f -> subgraph s {g}
                  subgraph p { subgraph s { h } -> i }
                }
                """,
                vertices: ["a red", "b red", "c", "d", "e", "f", "g", "h red", "i"],
                edges: ["a>b x", "a>i", "b>i", "c>d", "c>e", "d>e", "f>g", "h>i"]
            )
        }

        @Test func aListOfNodesSharesAStatement() throws {
            try expect(
                "digraph { a, b -> c, d [label=x]; e, f [color=red] }",
                vertices: ["a", "b", "c", "d", "e red", "f red"],
                edges: ["a>c x", "a>d x", "b>c x", "b>d x"]
            )
        }

        @Test func portsBelongToTheVertexBeforeThem() throws {
            try expect(
                "digraph { a:out -> b:in:nw; b:s -> \"c\":\"port 1\" -> a : e; \"d:x\" }",
                vertices: ["a", "b", "c", "d:x"],
                edges: ["a>b", "b>c", "c>a"]
            )
        }

        @Test func defaultsEndWithTheirSubgraph() throws {
            try expect(
                """
                digraph {
                  node [color=red] edge [label=x]
                  a -> b
                  { node [color=blue]; edge [label=y] c -> a }
                  d -> a
                }
                """,
                vertices: ["a red", "b red", "c blue", "d red"],
                edges: ["a>b x", "c>a y", "d>a x"]
            )
        }

        @Test func reopenedSubgraphsCombineLocalDefaultsWithCurrentOuterDefaults() throws {
            try expect(
                """
                digraph {
                  node [color=red] edge [label=x]
                  subgraph nodes { node [color=blue] a -> b }
                  subgraph links { edge [label=y] c -> a }
                  node [color=green] edge [label=z]
                  d -> a
                  subgraph nodes { e -> a }
                  subgraph links { f -> e }
                  g -> f
                }
                """,
                vertices: ["a blue", "b blue", "c red", "d green", "e blue", "f green", "g green"],
                edges: ["a>b x", "c>a y", "d>a z", "e>a z", "f>e y", "g>f z"]
            )
        }

        @Test func strictEdgeGroupsOnlyApplyNewDefaultsToNewEdges() throws {
            try expect(
                """
                strict digraph {
                  edge [label=first]
                  a -> b
                  edge [label=second]
                  {a c} -> {b d}
                  c -> b [label=explicit]
                }
                """,
                vertices: ["a", "b", "c", "d"],
                edges: ["a>b first", "a>d second", "c>b explicit", "c>d second"]
            )
        }

        @Test func strictGraphsKeepOneEdgeBetweenTwoVertices() throws {
            let edges = "a EDGE b [label=x]; a EDGE b [label=y]; b EDGE a; a EDGE a; a EDGE a"
            try expect("strict digraph { \(edges.replacingOccurrences(of: "EDGE", with: "->")) }", vertices: ["a", "b"], edges: ["a>a", "a>b y", "b>a"])
            try expect("Strict Graph { \(edges.replacingOccurrences(of: "EDGE", with: "--")) }", vertices: ["a", "b"], edges: ["a>a", "a>b y"])
            try expect("digraph { a -> b; a -> b }", vertices: ["a", "b"], edges: ["a>b", "a>b"])
        }

        @Test func everyFormOfNameIsRead() throws {
            try expect(
                "digraph { -1.5 -> .5 -> été->a_1->b }",
                vertices: ["-1.5", ".5", "a_1", "b", "été"],
                edges: [
                    "-1.5>.5", ".5>été", "a_1>b", "été>a_1",
                ]
            )
            try expect("digraph { \"a\" + \"b\" -> \"c\\\nd\" }", vertices: ["ab", "cd"], edges: ["ab>cd"])
            try expect("digraph { \"node\" -> \"Graph\" }", vertices: ["Graph", "node"], edges: ["node>Graph"])
        }

        @Test func formattedLabelsKeepTheirMarkup() throws {
            try expect(
                "digraph { a -> b [label=<<b>x;</b> // ]>, weight=2]; a [shape=box label=<a -- c>] }",
                vertices: ["a", "b"],
                edges: ["a>b <b>x;</b> // ]"]
            )
        }

        @Test(arguments: [
            #"<B TITLE="x>y">z</B>"#,
            "<B TITLE='x>y'>z</B>",
            "<!-- x>y -->z",
            "<!-- x<y -->z",
        ])
        func formattedLabelsKeepBracketsInsideMarkup(label: String) throws {
            try expect("digraph { a -> b [label=<\(label)>] }", vertices: ["a", "b"], edges: ["a>b \(label)"])
        }

        @Test func aByteOrderMarkIsNotPartOfTheText() throws {
            try expect("\u{FEFF}# made elsewhere\r\ndigraph {\r\na -> b\r\n}\r\n", vertices: ["a", "b"], edges: ["a>b"])
        }

        /// A file that does not follow the grammar must not come back as some other graph.
        @Test(arguments: [
            "digraph { a -> b", "digraph { { a }", "a -> b", "digraph a -> b }", "digraph { a -> }", "digraph { a -> ; b }", "digraph { -> a }",
            "digraph { a [label=x }", "digraph { a [label=\"x] }", "digraph { a [label=<x] }", "digraph { a ] }", "digraph { a b = }",
            "digraph { node }", "digraph { graph }", "graph { edge }", "digraph { a [color] }", "graph { edge [label=x shape] }",
            "digraph { a } /* unfinished",
            "digraph { a } }", "digraph { a } digraph { b }", "digraph { subgraph s }", "digraph { a: -> b }", "digraph { a /* b }",
        ])
        func malformedTextIsRefused(dot: String) {
            var graph = AdjacencyList()
            #expect(throws: SerializationError.self) { try GraphFormatter().read(dot, using: .dot(), into: &graph) }
            #expect(graph.vertexCount == 0, "a refused text must leave the graph as it was")
        }

        @Test func aRefusedTextNamesTheLine() {
            var graph = AdjacencyList()
            do {
                try GraphFormatter().read("digraph {\n  a -> b;\n  b -> ;\n}", using: .dot(), into: &graph)
                Issue.record("the edge has no end")
            } catch {
                #expect("\(error)".contains("line 3"), "\(error)")
            }
        }

        @Test func deeplyNestedSubgraphsAreRead() throws {
            let depth = 100_000
            for opening in ["{", "subgraph s {"] {
                let text = "digraph { a -> " + String(repeating: opening, count: depth) + "b" + String(repeating: "}", count: depth) + " }"
                try expect(text, vertices: ["a", "b"], edges: ["a>b"])
            }
        }
    }
#endif
