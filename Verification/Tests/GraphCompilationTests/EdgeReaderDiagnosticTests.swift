import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct EdgeReaderDiagnosticTests {
    @Test func missingStoredEdgeValue() async {
        await assertCompilation {
            """
            import Graphs
            func run(_ graph: AdjacencyList) {
                _ = graph.costs(.value)
                let _: CostDefinition<AdjacencyList, Int> = .value
            }
            """
        } diagnostics: {
            """
            import Graphs
            func run(_ graph: AdjacencyList) {
                _ = graph.costs(.value)
                                 ˄
                                 ╰─ error: 'value' is unavailable: '.value' uses the whole edge value of an EdgeValuedGraph as the cost. Use '.value(…)' to convert it, '.edge(…)' for a descriptor or '.property(…)' for a named property.
                let _: CostDefinition<AdjacencyList, Int> = .value
                                                             ˄
                                                             ╰─ error: 'value' is unavailable: '.value' uses the whole edge value of an EdgeValuedGraph as the cost. Use '.value(…)' to convert it, '.edge(…)' for a descriptor or '.property(…)' for a named property.
            }
            """
        }
    }

    @Test func chooseAReader() async {
        await assertCompilation {
            """
            import Graphs
            enum Fee: EdgeProperty { static let defaultValue: UInt = 1 }
            func run(_ graph: AdjacencyList, _ roads: WeightedGraph<Int, String>, _ fares: WeightedGraph<Int, UInt>) {
                _ = graph.costs(.property(Fee.self))
                _ = graph.costs(.edge { _ in UInt(2) })
                _ = roads.costs(.value { $0.count })
                _ = fares.costs(.value)
            }
            """
        } diagnostics: {
            ""
        }
    }

    #if !CORE_COMPLETIONS
        @Test func convertStoredLabel() async {
            await assertCompilation {
                """
                import Graphs
                func run(_ graph: WeightedGraph<Int, String>) {
                    _ = graph.shortestDistance(from: 0, to: 1, weight: .value { $0 == "local" ? UInt(1) : 5 })
                    _ = graph.shortestDistance(from: 0, to: 1, weight: .value)
                }
                """
            } diagnostics: {
                """
                import Graphs
                func run(_ graph: WeightedGraph<Int, String>) {
                    _ = graph.shortestDistance(from: 0, to: 1, weight: .value { $0 == "local" ? UInt(1) : 5 })
                    _ = graph.shortestDistance(from: 0, to: 1, weight: .value)
                                                                        ˄
                                                                        ╰─ error: 'value' is unavailable: '.value' uses the whole edge value of an EdgeValuedGraph as the cost. Use '.value(…)' to convert it, '.edge(…)' for a descriptor or '.property(…)' for a named property.
                }
                """
            }
        }
    #endif
}
