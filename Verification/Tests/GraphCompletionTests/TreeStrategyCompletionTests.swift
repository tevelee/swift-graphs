import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct TreeStrategyCompletionTests {
    @Test func theDefaultTreeCheckNeedsVerticesAndCustomChecksCanSupplyThem() throws {
        for (extra, listed) in [
            ("", false),
            (" & EdgeListGraph", false),
            (" & VertexListGraph", true),
            (" & VertexListGraph & EdgeListGraph", true),
        ] {
            let client = "func test<G: IncidenceGraph\(extra)>(_ graph: G) where G.VertexDescriptor: Hashable"
            let menu = try completions(in: "\(client) { _ = graph.1️⃣ }").map(\.name)
            #expect(menu.filter { $0 == "isTree()" }.count == (listed ? 1 : 0))
            #expect(menu.filter { $0 == "isTree(using:)" }.count == 1)
            if listed {
                let choices = try completions(in: "\(client) { _ = graph.isTree(using: .1️⃣) }")
                #expect(choices.filter(\.isStaticMethod).map(\.baseName).sorted() == ["bfs", "composite", "dfs", "singlePass"])
            }
        }
    }
}
