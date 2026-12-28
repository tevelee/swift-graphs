import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct VertexValueCompletionTests {
    private func readers(on expression: String) throws -> [String] {
        let code = """
            func inspect<G: IncidenceGraph & VertexValuedGraph>(
                _ graph: KeyedGraph<Int, String?, UInt>,
                _ dag: DAGView<KeyedGraph<Int, String?, UInt>>,
                _ generic: G,
                _ plain: InlineGraph<Int, SimpleEdge<Int>>
            ) where G.VertexDescriptor: Hashable {
                _ = \(expression).1️⃣
            }
            """
        let choices = try completions(in: code)
        #expect(choices.contains { $0.baseName == "outgoingEdges" }, "\(expression)")
        return choices.filter { $0.baseName == "storedValue" }.map(\.name)
    }

    @Test func viewsWithStoredValues() throws {
        for view in [
            "graph", "graph.reversed()", "graph.undirected()", "graph.memoized()", "graph.induced(by: [0, 1])",
            "graph.indexingIncomingEdges()", "dag", "dag.filterEdges { _ in true }.reversed()", "generic.memoized()",
        ] {
            #expect(try readers(on: view) == ["storedValue(of:)"], "\(view)")
        }
    }

    @Test func viewsWithoutStoredValues() throws {
        for view in ["plain", "plain.filterEdges { _ in true }", "plain.memoized()"] {
            #expect(try readers(on: view).isEmpty, "\(view)")
        }
    }
}
