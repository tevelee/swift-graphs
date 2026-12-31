import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct BoundPathsCompletionTests {
    @Test func predecessorProjectionsOnlyNeedAnIncidenceGraph() throws {
        for equatable in [false, true] {
            let equality = equatable ? ", G.EdgeDescriptor: Equatable" : ""
            let code = """
                func check<G: IncidenceGraph>(_ routes: BoundPaths<G, Int>) where G.VertexDescriptor: Hashable\(equality) {
                    _ = routes.1️⃣
                }
                """
            let choices = try completions(in: code).filter { $0.module == "Graphs" }
            let projections = choices.filter { $0.baseName == "tree" || $0.baseName == "makePredecessorGraph" }
            let expected = equatable ? ["makePredecessorGraph()", "tree()"] : ["makePredecessorGraph()"]
            #expect(projections.map(\.name).sorted() == expected)
        }
    }
}
