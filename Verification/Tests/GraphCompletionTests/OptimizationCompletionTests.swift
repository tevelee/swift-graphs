import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct OptimizationCompletionTests {
    private func operations(_ graph: String, requiring constraints: String = "") throws -> Set<String> {
        let clause = constraints.isEmpty ? "" : " where \(constraints)"
        let source = "func test<G: \(graph)>(_ graph: G)\(clause) { _ = graph.1️⃣ }"
        let names = ["flow", "maximumFlow", "minimumCostFlow", "minimumCut", "spanningTreeEdges"]
        let choices = try completions(in: source).filter { $0.module == "Graphs" && names.contains($0.baseName) }
        return Set(choices.map(\.name))
    }

    private let hashable = "G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable"
    private let network = "IncidenceGraph & VertexListGraph & EdgeListGraph"

    @Test func incidenceOnly() throws {
        #expect(try operations("IncidenceGraph").isEmpty)
        #expect(try operations(network, requiring: "G.EdgeDescriptor: Hashable").isEmpty)
    }

    @Test func verifySavedResults() throws {
        for (result, expected) in [
            ("MatchingResult<Int, Int>", ["verify(in:)"]),
            ("MatchingResult<Int, OpaqueEdge>", []),
            ("MaximumFlowResult<Int, Int, UInt>", ["verify(in:from:to:capacity:)"]),
            ("MaximumFlowResult<Int, Int, Double>", []),
        ] {
            let code = """
                struct OpaqueEdge {}
                func check(_ result: \(result)) { _ = result.1️⃣ }
                """
            let choices = try completions(in: code).filter { $0.module == "Graphs" }
            #expect(!choices.isEmpty, "\(result)")
            #expect(choices.filter { $0.baseName == "verify" }.map(\.name) == expected, "\(result)")
        }
    }

    #if FULL_COMPLETIONS
        @Test func spanningEdgesNeedOnlyHashableVertices() throws {
            let vertices = "G.VertexDescriptor: Hashable"
            #expect(try operations("IncidenceGraph", requiring: vertices) == ["spanningTreeEdges(using:)"])
            #expect(try operations(network, requiring: vertices) == ["spanningTreeEdges(using:)"])
        }

        @Test func flowNeedsVerticesAndOutgoingRows() throws {
            let edges = try operations("IncidenceGraph & EdgeListGraph", requiring: hashable)
            #expect(edges == ["spanningTreeEdges(using:)"])
            let vertices = try operations("IncidenceGraph & VertexListGraph", requiring: hashable)
            #expect(vertices == ["flow(from:to:)", "minimumCut(using:)", "spanningTreeEdges(using:)"])
        }

        @Test func rowAndListQueriesOfferTheSameOperations() throws {
            func methods(_ graph: String) throws -> [String] {
                let source = """
                    func test<G: \(graph)>(_ graph: G, _ s: G.VertexDescriptor) where \(hashable) {
                        _ = graph.flow(from: s, to: s).1️⃣
                    }
                    """
                return try completions(in: source).filter { $0.module == "Graphs" }.map(\.name).sorted()
            }
            let rows = try methods("IncidenceGraph & VertexListGraph")
            #expect(rows.count == 8)
            #expect(try rows == methods(network))
        }

        @Test func minimumCostStrategies() throws {
            let client = "func test(_ graph: WeightedGraph<Int, Int>) { _ = graph.flow(from: 0, to: 1).minimumCost(using: .1️⃣) }"
            let choices = try completions(in: client).filter { $0.module == "Graphs" && $0.isStaticMethod }
            #expect(Set(choices.map(\.name)) == ["successiveShortestPaths(capacity:unitCost:)"])
        }

        @Test func readableNetwork() throws {
            let choices = try operations(network, requiring: hashable)
            #expect(
                choices == [
                    "flow(from:to:)",
                    "minimumCut(weight:)", "minimumCut(using:)", "spanningTreeEdges(using:)",
                ]
            )
        }
    #else
        @Test func optimizationDisabled() throws {
            #expect(try operations(network, requiring: hashable).isEmpty)
            #expect(try operations("IncidenceGraph & VertexListGraph", requiring: hashable).isEmpty)
            let source = "func test(_ jobs: BipartiteGraphView<InlineGraph<Int, SimpleEdge<Int>>>) { _ = jobs.1️⃣ }"
            let choices = try completions(in: source)
            #expect(choices.contains { $0.baseName == "leftPartition" })
            #expect(!choices.contains { $0.baseName == "maximumMatching" })
        }
    #endif
}
