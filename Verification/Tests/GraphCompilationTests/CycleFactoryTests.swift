import CompilationTesting
import CompletionTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct CycleFactoryTests {
    @Test func outgoingRows() async throws {
        func client(_ factory: String) -> String {
            """
            import Graphs
            func check<G: IncidenceGraph & VertexListGraph>(_ graph: G) -> Bool where G.VertexDescriptor: Hashable {
                graph.isCyclic(using: .\(factory))
            }
            """
        }

        let choices = try completions(in: client("1️⃣")).filter(\.isStaticMethod).map(\.name)
        #expect(!choices.contains("depthFirst()"))
        for factory in ["dfs()", "unionFind()"] {
            #expect(choices.contains(factory))
            await assertCompilation(message: factory) {
                client(factory)
            } diagnostics: { "" }
        }
    }
}
