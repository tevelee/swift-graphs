import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct EdgeReaderCompletionTests {
    @Test func namedPropertiesRequireAnEdgePropertyGraph() throws {
        for (graph, expected) in [("Graph", 0), ("EdgeValuedGraph", 0), ("EdgePropertyGraph", 2), ("EdgePropertyGraph & EdgeValuedGraph", 2)] {
            let code = "func run<G: \(graph)>(_ graph: G) { _ = graph.costs(.1️⃣) }"
            let choices = try completions(in: code).filter { $0.module == "Graphs" }
            #expect(choices.contains { $0.baseName == "edge" }, "\(graph)")
            #expect(choices.filter { $0.baseName == "property" }.count == expected, "\(graph)")
        }
    }

    @Test func storedValueReadersAppearOnce() throws {
        func readers(_ source: String) throws -> [String] {
            try completions(in: source).filter { $0.baseName == "value" }.map(\.name).sorted()
        }
        let both = ["value", "value(:)"]
        #expect(try readers("func run<G: EdgeValuedGraph>(_ graph: G) { _ = graph.costs(.1️⃣) }") == both)
        #expect(try readers("func run(_ graph: WeightedGraph<Int, UInt>) { _ = graph.costs(.1️⃣) }") == both)
        #expect(try readers("let cost: CostDefinition<WeightedGraph<Int, UInt>, String> = .1️⃣") == ["value(:)"])
    }

    #if !CORE_COMPLETIONS
        @Test func wideStoredWeights() throws {
            let code = """
                @available(macOS 15, iOS 18, watchOS 11, tvOS 18, visionOS 2, *)
                func run(_ graph: WeightedGraph<Int, UInt128>) {
                    let _: UInt128? = graph.shortestDistance(from: 0, to: 1, using: .1️⃣)
                }
                """
            let choices = try completions(in: code).filter { $0.baseName == "dijkstra" }
            #expect(choices.filter { $0.name == "dijkstra()" }.count == 1)
        }
    #endif
}
