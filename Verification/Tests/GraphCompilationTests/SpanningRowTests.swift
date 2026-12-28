import CompilationTesting
import CompletionTesting
import Foundation
import Testing

#if FULL_COMPLETIONS
    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct SpanningRowTests {
        @Test(arguments: ["minimumSpanningForest", "spanningTreeEdges"])
        func supplyVerticesOnce(query: String) async throws {
            let client = """
                import Graphs
                func plan<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(_ graph: G) where G.VertexDescriptor: Hashable, G.Payload == Int {
                    _ = graph.\(query)(using: .1️⃣)
                }
                """
            let choices = try completions(in: client)
            for strategy in ["kruskal", "boruvka"] {
                for (suffix, call) in [("()", "()"), ("(weight:)", "(weight: .unit)")] {
                    #expect(choices.contains { $0.name == strategy + suffix })
                    await assertCompilation(message: strategy + suffix) {
                        client.replacingOccurrences(of: "1️⃣", with: strategy + call)
                    } diagnostics: {
                        ""
                    }
                }
            }
        }
    }
#endif
