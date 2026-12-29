import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct PlanarInputCompletionTests {
    @Test func planarityChoicesFollowTheAvailableListings() throws {
        for (extra, vertices, edges) in [
            ("", false, false),
            (" & VertexListGraph", true, false),
            (" & EdgeListGraph", false, true),
            (" & VertexListGraph & EdgeListGraph", true, true),
        ] {
            let client = "func test<G: IncidenceGraph\(extra)>(_ graph: G) where G.VertexDescriptor: Hashable"
            let menu = try completions(in: "\(client) { _ = graph.1️⃣ }").map(\.name)
            let bounds = menu.filter { $0.hasPrefix("satisfiesPlanarEdgeBound") }
            #if CORE_COMPLETIONS
                #expect(bounds.isEmpty)
            #else
                #expect(bounds.filter { $0 == "satisfiesPlanarEdgeBound()" }.count == (vertices ? 1 : 0))
                #expect(bounds.filter { $0 == "satisfiesPlanarEdgeBound(assumingSimpleGraph:)" }.count == (vertices && edges ? 1 : 0))
            #endif
            for (method, available, factories) in [
                ("planarEmbedding", vertices, ["leftRight"]),
                ("planarDrawing", vertices, ["chrobakPayne", "straightLine"]),
                ("isPlanar", edges, ["eulerFormula", "leftRight"]),
            ] {
                #expect(menu.filter { $0 == "\(method)(using:)" }.count == (available ? 1 : 0))
                #if CORE_COMPLETIONS
                    #expect(!menu.contains("\(method)()"))
                #else
                    #expect(menu.filter { $0 == "\(method)()" }.count == (available ? 1 : 0))
                    let choices = try completions(in: "\(client) { _ = graph.\(method)(using: .1️⃣) }")
                    #expect(choices.filter(\.isStaticMethod).map(\.baseName).sorted() == (available ? factories : []))
                #endif
            }
        }
    }
}
