import CompilationTesting
import CompletionTesting
import Testing

#if FULL_COMPLETIONS
    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct SpanningStrategyTests {
        @Test(arguments: [
            ".prim(startVertex: 0)",
            ".prim(weight: .unit, startVertex: 0)",
            ".prim().startingAt(0)",
            ".prim(weight: .unit).startingAt(0).observing { _ in }",
        ])
        func aStartSelectsOneComponent(_ strategy: String) async {
            await assertCompilation {
                """
                import Graphs
                func run(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.minimumSpanningForest(using: \(strategy))
                }
                """
            } diagnostics: {
                """
                import Graphs
                func run(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.minimumSpanningForest(using: \(strategy))
                              ˄
                              ╰─ error: 'minimumSpanningForest(using:)' is unavailable: A forest must span every component. Omit Prim's start vertex for a forest or use 'minimumSpanningTree(using:)' for one component.
                }
                """
            }
            await assertCompilation {
                """
                import Graphs
                func run(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.minimumSpanningTree(using: \(strategy))
                    _ = graph.spanningTreeEdges(using: \(strategy))
                }
                """
            } diagnostics: {
                ""
            }
        }

        @Test func wholeGraphStrategies() async throws {
            let client = """
                import Graphs
                func run(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.minimumSpanningForest(using: .1️⃣)
                }
                """
            let choices = try completions(in: client).filter { $0.baseName == "prim" }
            for name in ["prim()", "prim(weight:)"] {
                #expect(choices.contains { $0.name == name })
            }
            await assertCompilation {
                """
                import Graphs
                func run<A: MinimumSpanningForestAlgorithm>(_ graph: A.Graph, using strategy: A) {
                    _ = graph.minimumSpanningForest(using: strategy)
                    _ = graph.minimumSpanningForest(using: strategy.observing { _ in })
                }
                func run(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.minimumSpanningForest(using: .prim())
                    _ = graph.minimumSpanningForest(using: .prim(weight: .unit).observing { _ in })
                }
                """
            } diagnostics: {
                ""
            }
        }
    }
#endif
