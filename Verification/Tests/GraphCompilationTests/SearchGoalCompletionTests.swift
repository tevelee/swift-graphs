#if !CORE_COMPLETIONS
    import CompilationTesting
    import CompletionTesting
    import Foundation
    import Testing

    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct SearchGoalCompletionTests {
        @Test func attachGoalAfterChoosingAWeightedStrategy() async throws {
            for query in ["shortestDistance", "shortestPath"] {
                for strategy in [
                    "dijkstra()",
                    "dijkstra(weight: .value)",
                    "dijkstra(weight: .unit).withinCost(2)",
                    "dial(maximumEdgeWeight: 3)",
                    "dial(maximumEdgeWeight: 3, weight: .uniform(1))",
                    "zeroOneBFS()",
                    "zeroOneBFS(weight: .uniform(1))",
                ] {
                    let source = """
                        import Graphs
                        func run(_ graph: WeightedGraph<Int, UInt>) {
                            _ = graph.\(query)(from: 0, using: .\(strategy).1️⃣)
                        }
                        """
                    let goals = try completions(in: source).filter { $0.module == "Graphs" && $0.baseName == "until" }
                    #expect(goals.map(\.name) == ["until(:)"], "\(query) with \(strategy)")
                    await assertCompilation(message: "\(query) with \(strategy)") {
                        source.replacingOccurrences(of: "1️⃣", with: "until { $0 == 1 }")
                    } diagnostics: {
                        ""
                    }
                }
            }
        }

        @Test func aStoredStrategyNeedsHashableVerticesToAcceptAGoal() throws {
            for type in ["Dijkstra<G, UInt>", "Dial<G>"] {
                for (constraint, expected) in [("", 0), ("where G.VertexDescriptor: Equatable", 0), ("where G.VertexDescriptor: Hashable", 1)] {
                    let source = "import Graphs\nfunc run<G: IncidenceGraph>(_ search: \(type)) \(constraint) { _ = search.1️⃣ }"
                    let menu = try completions(in: source).filter { $0.module == "Graphs" }
                    #expect(menu.contains { $0.baseName == "shortestDistances" })
                    let goals = menu.filter { $0.baseName == "until" }
                    #expect(goals.count == expected, "\(type) \(constraint)")
                }
            }
        }
    }
#endif
