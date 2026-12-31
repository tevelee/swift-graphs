import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct InlineEdgeCompletionTests {
    @Test func savedFlowCapacityReaders() throws {
        for (graph, edge, expected) in [
            ("InlineGraph<Int, SimpleEdge<Int>>", "SimpleEdge<Int>", []),
            ("WeightedGraph<Int, UInt>", "KeyedEdge<Int>", ["value", "value(:)"]),
            ("WeightedGraph<Int, String>", "KeyedEdge<Int>", ["value(:)"]),
        ] {
            let code = """
                func check(_ graph: \(graph), _ flow: MaximumFlowResult<Int, \(edge), UInt>) throws {
                    try flow.verify(in: graph, from: 0, to: 1, capacity: .1️⃣)
                }
                """
            let choices = try completions(in: code)
            #expect(choices.contains { $0.name == "edge(:)" })
            #expect(choices.filter { $0.baseName == "value" }.map(\.name).sorted() == expected, "\(graph)")
        }
    }

    @Test func inferredCostGuidance() throws {
        let choices = try completions(in: "func read(_ graph: InlineGraph<Int, SimpleEdge<Int>>) { _ = graph.costs(.1️⃣) }")
        #expect(!choices.contains { $0.name == "value(:)" })
        // Some toolchains offer the property before the cost type is known.
        if let value = choices.first(where: { $0.name == "value" }) {
            #expect(value.documentation?.contains("EdgeValuedGraph") == true)
            #expect(value.documentation?.contains(".edge(") == true)
        }
    }
}
