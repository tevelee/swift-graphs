import Graphs
import PropertyBased
import Testing

#if !GRAPHS_USES_TRAITS || (GRAPHS_ANALYSIS && GRAPHS_ADVANCED && GRAPHS_CONNECTIVITY)
    /// Views and wrappers that pass a whole graph through must not change any answer about it.
    @Suite(.replaySeed)
    struct WrapperProperties {
        /// An undirected view answers alike inside every wrapper that keeps all of it: filters that accept
        /// everything, memoizing, reversing and computed properties. Several algorithms treat the two
        /// incidences of an undirected edge as one edge only when the graph says it is undirected.
        @Test func passThroughWrappersOfAnUndirectedViewChangeNoAnswer() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 10)) { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                compare(
                    graphAnswers(undirected, built),
                    with: [
                        ("filterVertices { _ in true }", graphAnswers(undirected.filterVertices { _ in true }, built)),
                        ("filterEdges { _ in true }", graphAnswers(undirected.filterEdges { _ in true }, built)),
                        ("memoized()", graphAnswers(undirected.memoized(), built)),
                        ("reversed()", graphAnswers(undirected.reversed(), built)),
                        (
                            "withEdgeProperty(for: PassThroughMark.self) { _, _ in 0 }",
                            graphAnswers(undirected.withEdgeProperty(for: PassThroughMark.self) { _, _ in 0 }, built)
                        ),
                        (
                            "withVertexProperty(for: PassThroughMark.self) { _, _ in 0 }",
                            graphAnswers(undirected.withVertexProperty(for: PassThroughMark.self) { _, _ in 0 }, built)
                        ),
                    ],
                    of: "graph.undirected()",
                    spec: spec
                )
            }
        }

        /// The same wrappers around a directed adjacency list, with reversing applied twice, answer as the
        /// list does. So does an undirected view filtered back to the direction in which each edge is stored.
        @Test func passThroughWrappersOfADirectedGraphChangeNoAnswer() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 10)) { spec in
                let built = Built(spec)
                let graph = built.graph
                compare(
                    graphAnswers(graph, built),
                    with: [
                        ("filterVertices { _ in true }", graphAnswers(graph.filterVertices { _ in true }, built)),
                        ("filterEdges { _ in true }", graphAnswers(graph.filterEdges { _ in true }, built)),
                        ("memoized()", graphAnswers(graph.memoized(), built)),
                        ("reversed().reversed()", graphAnswers(graph.reversed().reversed(), built)),
                        ("undirected().filterEdges { !$0.flipped }", graphAnswers(graph.undirected().filterEdges { !$0.flipped }, built)),
                        (
                            "undirected().filterEdges { !$0.flipped }.memoized()",
                            graphAnswers(graph.undirected().filterEdges { !$0.flipped }.memoized(), built)
                        ),
                        (
                            "withEdgeProperty(for: PassThroughMark.self) { _, _ in 0 }",
                            graphAnswers(graph.withEdgeProperty(for: PassThroughMark.self) { _, _ in 0 }, built)
                        ),
                        (
                            "withVertexProperty(for: PassThroughMark.self) { _, _ in 0 }",
                            graphAnswers(graph.withVertexProperty(for: PassThroughMark.self) { _, _ in 0 }, built)
                        ),
                    ],
                    of: "graph",
                    spec: spec
                )
            }
        }

        /// Reports the first answer each wrapper gives differently from the unwrapped graph.
        private func compare(_ expected: [GraphAnswer], with wrappers: [(String, [GraphAnswer])], of base: String, spec: GraphSpec) {
            for (wrapper, answers) in wrappers {
                guard let differing = zip(expected, answers).first(where: { $0.value != $1.value }) else { continue }
                let (want, got) = differing
                verify(
                    false,
                    else: Counterexample(
                        summary: "\(base).\(wrapper) answers \(want.call) differently from \(base)",
                        call: "\(base).\(wrapper).\(want.call)",
                        spec: spec,
                        expected: want.value,
                        actual: got.value,
                        assertion: want.isBool ? "result == \(want.value)" : nil
                    )
                )
            }
        }
    }

    /// One question asked of a graph, with its answer.
    struct GraphAnswer {
        var call: String
        var value: String
        var isBool = false
    }

    /// Answers about a graph's structure, with vertices named by spec index and sets sorted, so that
    /// answers that do not depend on adjacency order compare across wrappers.
    func graphAnswers<G: IncidenceGraph & VertexListGraph & EdgeListGraph & BidirectionalGraph>(
        _ graph: G,
        _ built: Built
    ) -> [GraphAnswer] where G.VertexDescriptor == Built.Vertex, G.EdgeDescriptor: Hashable {
        func groups(_ components: [[Built.Vertex]]) -> String {
            "\(components.map { $0.map(built.id).sorted() }.sorted { $0.lexicographicallyPrecedes($1) })"
        }
        let ordering = graph.orderVertices(using: .smallestLastVertex()).orderedVertices.map(built.id)
        let cuts = graph.articulationPoints()
        return [
            GraphAnswer(call: "isCyclic()", value: "\(graph.isCyclic())", isBool: true),
            GraphAnswer(call: "isTree()", value: "\(graph.isTree())", isBool: true),
            GraphAnswer(call: "isConnected()", value: "\(graph.isConnected())", isBool: true),
            GraphAnswer(call: "isBipartite()", value: "\(graph.isBipartite())", isBool: true),
            GraphAnswer(call: "hasEulerianPath()", value: "\(graph.hasEulerianPath())", isBool: true),
            GraphAnswer(call: "hasEulerianCycle()", value: "\(graph.hasEulerianCycle())", isBool: true),
            GraphAnswer(call: "eulerianPath()?.edges.count", value: graph.eulerianPath().map { "\($0.edges.count)" } ?? "nil"),
            GraphAnswer(call: "topologicalSort().hasCycle", value: "\(graph.topologicalSort().hasCycle)", isBool: true),
            GraphAnswer(call: "connectedComponents().components", value: groups(graph.connectedComponents().components)),
            GraphAnswer(call: "stronglyConnectedComponents().components", value: groups(graph.stronglyConnectedComponents().components)),
            GraphAnswer(call: "articulationPoints().cutVertices", value: "\(cuts.cutVertices.map(built.id).sorted())"),
            GraphAnswer(call: "articulationPoints().bridges.count", value: "\(cuts.bridges.count)"),
            GraphAnswer(call: "findCliques().cliques", value: groups(graph.findCliques().cliques)),
            GraphAnswer(call: "orderVertices(using: .smallestLastVertex()).orderedVertices", value: "\(ordering)"),
            GraphAnswer(call: "colorGraph(using: .greedy()).colorCount", value: "\(graph.colorGraph(using: .greedy()).colorCount)"),
            GraphAnswer(call: "colorGraph(using: .dsatur()).colorCount", value: "\(graph.colorGraph(using: .dsatur()).colorCount)"),
        ]
    }

    /// A computed property that no algorithm reads.
    enum PassThroughMark: VertexProperty, EdgeProperty {
        static let defaultValue = 0
    }
#endif
