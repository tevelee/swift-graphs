import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct ComponentCompletionTests {
    @Test func savedCondensation() throws {
        func choices(_ type: String) throws -> Set<String> {
            let menu = try completions(in: "func test(_ value: \(type)) { _ = value.1️⃣ }")
            return Set(menu.filter { $0.baseName == "condensation" }.map(\.name))
        }

        #expect(try choices("StronglyConnectedComponentsResult<Int>") == ["condensation(in:)", "condensation(in:initialEdgeValue:accumulate:)"])
        #expect(try choices("ConnectedComponentsResult<Int>").isEmpty)
        #if CORE_COMPLETIONS
            #expect(try choices("WeightedGraph<Int, UInt>").isEmpty)
        #endif
    }
}
