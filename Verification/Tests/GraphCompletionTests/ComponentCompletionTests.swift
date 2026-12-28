import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct ComponentCompletionTests {
    @Test func componentQueriesFollowAvailableInputs() throws {
        func queries(_ declaration: String, on receiver: String) throws -> Set<String> {
            let menu = try completions(in: "func test\(declaration) { _ = \(receiver).1️⃣ }")
            return Set(menu.filter { $0.module == "Graphs" }.map(\.name))
        }

        let outgoing = "<G: IncidenceGraph>(_ graph: G)"
        #expect(try !queries(outgoing, on: "graph").contains("components"))
        let strategies: Set<String> = ["weak(using:)", "strong(using:)"]
        #expect(try queries(outgoing + " where G.VertexDescriptor: Hashable", on: "graph.components") == strategies)
        let graph = "(_ graph: WeightedGraph<Int, UInt>)"
        #if CORE_COMPLETIONS
            #expect(try queries(graph, on: "graph.components") == strategies)
        #else
            let builtIns: Set<String> = [
                "weak()", "strong()", "weakSequence()", "strongSequence()", "weak(storingLabelsIn:)",
                "condensation()", "condensation(using:)",
            ]
            #expect(try queries(graph, on: "graph.components") == strategies.union(builtIns))
            let indexed = "<G: BidirectionalGraph & VertexListGraph>(_ graph: G)"
            #expect(try queries(indexed, on: "graph.components") == ["weak(storingLabelsIn:)"])
        #endif
    }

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
