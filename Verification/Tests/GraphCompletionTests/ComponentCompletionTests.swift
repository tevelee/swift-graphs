import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct ComponentCompletionTests {
    @Test func componentQueriesFollowAvailableInputs() throws {
        func queries(_ declaration: String, on receiver: String) throws -> [String] {
            let menu = try completions(in: "func test\(declaration) { _ = \(receiver).1️⃣ }")
            return menu.filter { $0.module == "Graphs" }.map(\.name).sorted()
        }

        let outgoing = "<G: IncidenceGraph>(_ graph: G)"
        #expect(try !queries(outgoing, on: "graph").contains("components"))
        let strategies = ["strong(using:)", "weak(using:)"]
        #expect(try queries(outgoing + " where G.VertexDescriptor: Hashable", on: "graph.components") == strategies)
        let graph = "(_ graph: WeightedGraph<Int, UInt>)"
        let listed = "<G: IncidenceGraph & VertexListGraph>(_ graph: G) where G.VertexDescriptor: Hashable"
        let indexed = "<G: BidirectionalGraph & VertexListGraph>(_ graph: G)"
        #if CORE_COMPLETIONS
            #expect(try queries(graph, on: "graph.lazy.components") == strategies)
            #expect(try queries(graph, on: "graph.components") == strategies)
            #expect(try queries(listed, on: "graph.components") == strategies)
            #expect(try !queries(indexed, on: "graph").contains("components"))
        #else
            #expect(try queries(graph, on: "graph.lazy.components") == (strategies + ["weak()", "strong()"]).sorted())
            let builtIns = [
                "weak()", "strong()", "weakSequence()", "strongSequence()", "weak(storingLabelsIn:)",
                "condensation()", "condensation(using:)",
            ]
            let all = (strategies + builtIns).sorted()
            #expect(try queries(graph, on: "graph.components") == all)
            #expect(try queries(listed, on: "graph.components") == all)
            #expect(try queries(indexed + " where G.VertexDescriptor: Hashable", on: "graph.components") == all)
            #expect(try queries(indexed, on: "graph.components") == ["weak(storingLabelsIn:)"])
        #endif
    }

    @Test func lazyComponentsOfferOnlyStreamingStrategies() throws {
        for (operation, strategy) in [("weak", "dfs()"), ("strong", "tarjan()")] {
            let client = "func test(_ graph: WeightedGraph<Int, UInt>) { _ = graph.lazy.components.\(operation)(using: .1️⃣) }"
            let factories = try completions(in: client).filter(\.isStaticMethod).map(\.name)
            #if CORE_COMPLETIONS
                #expect(factories.isEmpty)
            #else
                #expect(factories == [strategy])
            #endif
        }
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
