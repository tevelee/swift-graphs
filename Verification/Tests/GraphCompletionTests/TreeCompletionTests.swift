import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct TreeCompletionTests {
    @Test func indexedPaths() throws {
        for expression in ["graph.rooted(at: 0)!", "graph.rootedForest()!", "graph.undirected().tree()!", "graph.undirected().forest()!"] {
            let code = "func test(_ graph: WeightedGraph<Int, UInt>) { _ = \(expression).1️⃣ }"
            let paths = try completions(in: code).filter { $0.module == "Graphs" && $0.baseName == "path" }
            let expected = expression == "graph.rooted(at: 0)!" ? ["path(from:to:)", "path(to:)"] : ["path(from:to:)"]
            #expect(paths.map(\.name).sorted() == expected, "\(expression)")
        }
    }
}
