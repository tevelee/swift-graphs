import CompilationTesting
import CompletionTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct BipartiteMatchingClientTests {
    @Test func restoreFromSelectedEdges() async throws {
        let menu = try completions(in: "import Graphs\nlet pairs: MatchingResult<Int, String>? = .1️⃣")
        #expect(menu.filter { $0.name == "init(matchingEdges:in:)" }.count == 1)
        await assertCompilation {
            """
            import Graphs
            func restore<G: IncidenceGraph & BipartiteGraph>(_ graph: G, _ edges: some Sequence<G.EdgeDescriptor>)
                -> MatchingResult<G.VertexDescriptor, G.EdgeDescriptor>?
            {
                .init(matchingEdges: edges, in: graph)
            }
            """
        } diagnostics: {
            ""
        }
    }
}
