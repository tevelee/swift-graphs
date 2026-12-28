import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct OptimizationCompletionTests {
    private func operations(_ graph: String, requiring constraints: String = "") throws -> Set<String> {
        let clause = constraints.isEmpty ? "" : " where \(constraints)"
        let source = "func test<G: \(graph)>(_ graph: G)\(clause) { _ = graph.1️⃣ }"
        let names = ["maximumFlow", "minimumCostFlow", "minimumCut", "spanningTreeEdges"]
        let choices = try completions(in: source).filter { $0.module == "Graphs" && names.contains($0.baseName) }
        return Set(choices.map(\.name))
    }

    private let hashable = "G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable"
    private let network = "IncidenceGraph & VertexListGraph & EdgeListGraph"

    @Test func incidenceOnly() throws {
        #expect(try operations("IncidenceGraph").isEmpty)
        #expect(try operations(network, requiring: "G.EdgeDescriptor: Hashable").isEmpty)
    }

    #if FULL_COMPLETIONS
        @Test func spanningEdgesNeedOnlyHashableVertices() throws {
            let vertices = "G.VertexDescriptor: Hashable"
            #expect(try operations("IncidenceGraph", requiring: vertices) == ["spanningTreeEdges(using:)"])
            #expect(try operations(network, requiring: vertices) == ["spanningTreeEdges(using:)"])
        }

        @Test func onlyCustomCutsCanUseJustTheVertexList() throws {
            let edges = try operations("IncidenceGraph & EdgeListGraph", requiring: hashable)
            #expect(edges == ["spanningTreeEdges(using:)"])
            let vertices = try operations("IncidenceGraph & VertexListGraph", requiring: hashable)
            #expect(vertices == ["minimumCut(using:)", "spanningTreeEdges(using:)"])
        }

        @Test func readableNetwork() throws {
            let choices = try operations(network, requiring: hashable)
            #expect(
                choices == [
                    "maximumFlow(from:to:capacity:)", "maximumFlow(from:to:capacity:storingEdgeFlowsIn:)",
                    "maximumFlow(from:to:using:)", "maximumFlow(from:to:storingEdgeFlowsIn:using:)",
                    "minimumCostFlow(from:to:capacity:unitCost:)", "minimumCostFlow(from:to:capacity:unitCost:demand:)",
                    "minimumCostFlow(from:to:using:)", "minimumCostFlow(from:to:demand:using:)",
                    "minimumCut(weight:)", "minimumCut(using:)", "spanningTreeEdges(using:)",
                ]
            )
        }
    #else
        @Test func optimizationDisabled() throws {
            #expect(try operations(network, requiring: hashable).isEmpty)
        }
    #endif
}
