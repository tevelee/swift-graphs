import Graphs
import PropertyBased
import Testing

#if !GRAPHS_USES_TRAITS || (GRAPHS_ANALYSIS && GRAPHS_ADVANCED)
    /// Views and wrappers that pass a whole graph through must not change any answer about it.
    @Suite(.replaySeed)
    struct WrapperProperties {
        /// An undirected view answers alike inside every wrapper that keeps all of it: filters that accept
        /// everything, memoizing, reversing and a computed edge property. Several algorithms treat the two
        /// incidences of an undirected edge as one edge only when the graph says it is undirected.
        @Test func passThroughWrappersOfAnUndirectedViewChangeNoAnswer() async {
            await propertyCheck(count: iterations, input: GraphGen.graph(edges: 0 ... 10)) { spec in
                let built = Built(spec)
                let undirected = built.graph.undirected()
                let expected = undirectedAnswers(undirected, built)
                let wrappers = [
                    ("filterVertices { _ in true }", undirectedAnswers(undirected.filterVertices { _ in true }, built)),
                    ("filterEdges { _ in true }", undirectedAnswers(undirected.filterEdges { _ in true }, built)),
                    ("memoized()", undirectedAnswers(undirected.memoized(), built)),
                    ("reversed()", undirectedAnswers(undirected.reversed(), built)),
                    (
                        "withEdgeProperty(for: PassThroughMark.self) { _, _ in 0 }",
                        undirectedAnswers(undirected.withEdgeProperty(for: PassThroughMark.self) { _, _ in 0 }, built)
                    ),
                ]
                for (wrapper, answers) in wrappers {
                    guard let differing = zip(expected, answers).first(where: { $0.value != $1.value }) else { continue }
                    let (want, got) = differing
                    verify(
                        false,
                        else: Counterexample(
                            summary: "graph.undirected().\(wrapper) answers \(want.call) differently from graph.undirected()",
                            call: "graph.undirected().\(wrapper).\(want.call)",
                            spec: spec,
                            expected: want.value,
                            actual: got.value,
                            assertion: want.isBool ? "result == \(want.value)" : nil
                        )
                    )
                }
            }
        }
    }

    /// One question asked of a graph, with its answer.
    struct GraphAnswer {
        var call: String
        var value: String
        var isBool = false
    }

    /// Answers that depend on whether the graph's edges are undirected, with vertices named by spec index.
    func undirectedAnswers<G: IncidenceGraph & VertexListGraph & EdgeListGraph & BidirectionalGraph>(
        _ graph: G,
        _ built: Built
    ) -> [GraphAnswer] where G.VertexDescriptor == Built.Vertex {
        let ordering = graph.orderVertices(using: .smallestLastVertex()).orderedVertices.map(built.id)
        return [
            GraphAnswer(call: "isCyclic()", value: "\(graph.isCyclic())", isBool: true),
            GraphAnswer(call: "isTree()", value: "\(graph.isTree())", isBool: true),
            GraphAnswer(call: "isConnected()", value: "\(graph.isConnected())", isBool: true),
            GraphAnswer(call: "hasEulerianPath()", value: "\(graph.hasEulerianPath())", isBool: true),
            GraphAnswer(call: "hasEulerianCycle()", value: "\(graph.hasEulerianCycle())", isBool: true),
            GraphAnswer(call: "eulerianPath()?.edges.count", value: graph.eulerianPath().map { "\($0.edges.count)" } ?? "nil"),
            GraphAnswer(call: "orderVertices(using: .smallestLastVertex()).orderedVertices", value: "\(ordering)"),
            GraphAnswer(call: "colorGraph(using: .greedy()).colorCount", value: "\(graph.colorGraph(using: .greedy()).colorCount)"),
        ]
    }

    /// A computed edge property that no algorithm reads.
    enum PassThroughMark: EdgeProperty {
        static let defaultValue = 0
    }
#endif
