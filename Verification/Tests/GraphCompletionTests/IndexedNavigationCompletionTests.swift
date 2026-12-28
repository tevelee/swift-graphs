import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct IndexedNavigationCompletionTests {
    @Test func indexedNavigation() throws {
        for expression in ["graph.rooted(at: 0)!", "graph.rootedForest()!"] {
            let code = "func test(_ graph: WeightedGraph<Int, UInt>) { _ = \(expression).1️⃣ }"
            let names = ["ancestors", "children", "parent"]
            let entries = try completions(in: code).filter { $0.module == "Graphs" && names.contains($0.baseName) }
            #expect(entries.map(\.name).sorted() == ["ancestors(of:)", "children(of:)", "parent(of:)"], "\(expression)")
        }
    }
}
