import CompilationTesting
import CompletionTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct GeneralMatchingClientTests {
    @Test func restoreFromSelectedEdges() async throws {
        let menu = try completions(in: "import Graphs\nlet pairs: GeneralMatchingResult<Int, String>? = .1️⃣")
        #expect(menu.filter { $0.name == "init(matchingEdges:in:)" }.count == 1)
        await assertCompilation {
            """
            import Graphs
            func restore<G: IncidenceGraph & VertexListGraph>(_ graph: G, _ edges: some Sequence<G.EdgeDescriptor>)
                -> GeneralMatchingResult<G.VertexDescriptor, G.EdgeDescriptor>? where G.VertexDescriptor: Hashable
            {
                .init(matchingEdges: edges, in: graph)
            }
            """
        } diagnostics: {
            ""
        }
    }
}
