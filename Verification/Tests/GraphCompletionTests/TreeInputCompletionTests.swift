import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct TreeInputCompletionTests {
    @Test func treeIndexesNeedVerticesAndUnrootedIndexesNeedBothDirections() throws {
        for (capabilities, rooted, unrooted) in [
            ("IncidenceGraph", false, false),
            ("IncidenceGraph & EdgeListGraph", false, false),
            ("IncidenceGraph & VertexListGraph", true, false),
            ("UndirectedIncidenceGraph", false, false),
            ("UndirectedIncidenceGraph & VertexListGraph", true, true),
            ("UndirectedIncidenceGraph & VertexListGraph & EdgeListGraph", true, true),
        ] {
            let client = "func test<G: \(capabilities)>(_ g: G) where G.VertexDescriptor: Hashable"
            let menu = try completions(in: "\(client) { _ = g.1️⃣ }").map(\.name)
            for name in ["rooted(at:)", "rootedForest()"] {
                #expect(menu.filter { $0 == name }.count == (rooted ? 1 : 0))
            }
            for name in ["tree()", "forest()"] {
                #expect(menu.filter { $0 == name }.count == (unrooted ? 1 : 0))
            }
        }
    }
}
