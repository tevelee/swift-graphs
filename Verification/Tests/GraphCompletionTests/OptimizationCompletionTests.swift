import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct OptimizationCompletionTests {
    @Test func inspectSavedFlow() throws {
        let code = "func inspect(_ result: MaximumFlowResult<Int, Int, UInt>) { _ = result.1️⃣ }"
        let choices = try completions(in: code).filter { $0.module == "Graphs" }
        #expect(choices.filter { $0.baseName == "saturatedEdges" }.map(\.name) == ["saturatedEdges(in:)"])
    }

    private func operations(_ graph: String, requiring constraints: String = "") throws -> Set<String> {
        let clause = constraints.isEmpty ? "" : " where \(constraints)"
        let source = "func test<G: \(graph)>(_ graph: G)\(clause) { _ = graph.1️⃣ }"
        let names = ["flow", "maximumFlow", "minimumCostFlow", "minimumCut", "spanningTreeEdges"]
        let choices = try completions(in: source).filter { $0.module == "Graphs" && names.contains($0.baseName) }
        return Set(choices.map(\.name))
    }

    private let hashable = "G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable"
    private let network = "IncidenceGraph & VertexListGraph & EdgeListGraph"

    @Test func matchingMembership() throws {
        for kind in ["MatchingResult", "GeneralMatchingResult"] {
            for edge in ["Int", "OpaqueEdge"] {
                let code = """
                    struct OpaqueEdge {}
                    func check(_ result: \(kind)<Int, \(edge)>) { _ = result.1️⃣ }
                    """
                let choices = try completions(in: code).filter { $0.module == "Graphs" && $0.baseName == "contains" }
                #expect(choices.map(\.name).sorted() == ["contains(edge:)", "contains(vertex:)"], "\(kind) with \(edge)")
            }
        }
    }

    @Test func incidenceOnly() throws {
        #expect(try operations("IncidenceGraph").isEmpty)
        #expect(try operations(network, requiring: "G.EdgeDescriptor: Hashable").isEmpty)
    }

    @Test func matchingNeedsPartitionsAndOutgoingEdges() throws {
        let source = "func test<G: BipartiteGraph & IncidenceGraph>(_ jobs: G) { _ = jobs.1️⃣ }"
        let choices = try completions(in: source).filter { $0.module == "Graphs" }
        #expect(choices.contains { $0.baseName == "leftPartition" })
        let matching = choices.filter { $0.baseName == "maximumMatching" }.map(\.name)
        #if FULL_COMPLETIONS
            #expect(
                matching.sorted() == [
                    "maximumMatching()", "maximumMatching(storingPartnersIn:)",
                    "maximumMatching(storingPartnersIn:using:)", "maximumMatching(using:)",
                ]
            )
        #else
            #expect(matching.isEmpty)
        #endif
    }

    @Test func verifySavedResults() throws {
        for (result, expected) in [
            ("MatchingResult<Int, Int>", ["verify(in:)"]),
            ("MatchingResult<Int, Offer>", ["verify(in:)"]),
            ("MatchingResult<Int, OpaqueEdge>", []),
            ("MaximumFlowResult<Int, Int, UInt>", ["verify(in:from:to:capacity:)"]),
            ("MaximumFlowResult<Int, Int, Double>", []),
            ("GraphColoring<Int, String>", ["verify(in:)"]),
        ] {
            let code = """
                struct Offer: Equatable { let shift: Int }
                struct OpaqueEdge {}
                func check(_ result: \(result)) { _ = result.1️⃣ }
                """
            let choices = try completions(in: code).filter { $0.module == "Graphs" }
            #expect(!choices.isEmpty, "\(result)")
            // A matching is also a graph, even when its original edges are opaque.
            let inherited = result.hasPrefix("MatchingResult<") ? ["verify(bipartition:)", "verify(oddCycle:)"] : []
            let verifiers = choices.filter { $0.baseName == "verify" }.map(\.name)
            #expect(verifiers.sorted() == (expected + inherited).sorted(), "\(result)")
        }
    }

    #if FULL_COMPLETIONS
        @Test func matchingStrategiesFollowTheAvailableVertices() throws {
            let assignment = ["hopcroftKarp()", "hungarian(maximizing:)", "hungarian(minimizing:)"]
            for (capabilities, expected) in [
                ("BipartiteGraph", assignment),
                ("VertexListGraph", ["blossom()"]),
                ("BipartiteGraph & VertexListGraph", ["blossom()"] + assignment),
            ] {
                for output in ["", "storingPartnersIn: &partners, "] {
                    let source = """
                        func test<G: IncidenceGraph & \(capabilities)>(_ graph: G) where G.VertexDescriptor: Hashable {
                            var partners = DictionaryPropertyMap<G.VertexDescriptor, G.VertexDescriptor?>(defaultValue: nil)
                            _ = graph.maximumMatching(\(output)using: .1️⃣)
                        }
                        """
                    let choices = try completions(in: source).filter { $0.module == "Graphs" && $0.isStaticMethod }
                    #expect(choices.map(\.name).sorted() == expected, "\(capabilities) \(output)")
                }
            }
        }

        @Test func spanningEdgesNeedOnlyHashableVertices() throws {
            let vertices = "G.VertexDescriptor: Hashable"
            #expect(try operations("IncidenceGraph", requiring: vertices) == ["spanningTreeEdges(using:)"])
            #expect(try operations(network, requiring: vertices) == ["spanningTreeEdges(using:)"])
        }

        private var networkOperations: Set<String> {
            [
                "maximumFlow(from:to:capacity:)", "maximumFlow(from:to:capacity:storingEdgeFlowsIn:)",
                "maximumFlow(from:to:using:)", "maximumFlow(from:to:storingEdgeFlowsIn:using:)",
                "minimumCostFlow(from:to:capacity:unitCost:)", "minimumCostFlow(from:to:capacity:unitCost:demand:)",
                "minimumCostFlow(from:to:using:)", "minimumCostFlow(from:to:demand:using:)",
                "minimumCut(using:)", "minimumCut(weight:)", "spanningTreeEdges(using:)",
            ]
        }

        @Test func cutsAndFlowsNeedVerticesAndOutgoingRows() throws {
            let edges = try operations("IncidenceGraph & EdgeListGraph", requiring: hashable)
            #expect(edges == ["spanningTreeEdges(using:)"])
            let vertices = try operations("IncidenceGraph & VertexListGraph", requiring: hashable)
            #expect(vertices == networkOperations)
        }

        @Test func rowAndListQueriesOfferTheSameOperations() throws {
            func methods(_ graph: String) throws -> [String] {
                let source = """
                    func test<G: \(graph)>(_ graph: G, _ s: G.VertexDescriptor) where \(hashable) {
                        _ = graph.1️⃣
                    }
                    """
                return try completions(in: source).filter {
                    $0.module == "Graphs" && ["maximumFlow", "minimumCostFlow"].contains($0.baseName)
                }.map(\.name).sorted()
            }
            let rows = try methods("IncidenceGraph & VertexListGraph")
            #expect(rows.count == 8)
            #expect(try rows == methods(network))
        }

        @Test func minimumCostStrategies() throws {
            let client = "func test(_ graph: WeightedGraph<Int, Int>) { _ = graph.minimumCostFlow(from: 0, to: 1, using: .1️⃣) }"
            let choices = try completions(in: client).filter { $0.module == "Graphs" && $0.isStaticMethod }
            #expect(Set(choices.map(\.name)) == ["successiveShortestPaths(capacity:unitCost:)"])
        }

        @Test func readableNetwork() throws {
            let choices = try operations(network, requiring: hashable)
            #expect(choices == networkOperations)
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
