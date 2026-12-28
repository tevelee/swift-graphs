import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct EdgeReaderCompletionTests {
    @Test func storedValueReadersAppearOnce() throws {
        func readers(_ source: String) throws -> [String] {
            try completions(in: source).filter { $0.baseName == "value" }.map(\.name).sorted()
        }
        let both = ["value", "value(:)"]
        #expect(try readers("func run<G: EdgeValuedGraph>(_ graph: G) { _ = graph.costs(.1️⃣) }") == both)
        #expect(try readers("func run(_ graph: WeightedGraph<Int, UInt>) { _ = graph.costs(.1️⃣) }") == both)
        #expect(try readers("let cost: CostDefinition<WeightedGraph<Int, UInt>, String> = .1️⃣") == ["value(:)"])
    }
}
