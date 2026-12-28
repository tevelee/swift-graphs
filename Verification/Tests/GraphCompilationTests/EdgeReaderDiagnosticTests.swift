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

    @Test func inlineEdgeFields() async {
        await assertCompilation {
            #"""
            import Graphs
            struct Trip: EdgeProtocol, Hashable {
                let source, destination: Int
                let seats: UInt
            }
            func read(_ graph: InlineGraph<Int, Trip>, _ flow: MaximumFlowResult<Int, Trip, UInt>) throws {
                _ = graph.costs(.edge(\.seats))
                try flow.verify(in: graph, from: 0, to: 1, capacity: .edge { $0.seats })
                _ = graph.costs(.value(\.seats))
                try flow.verify(in: graph, from: 0, to: 1, capacity: .value { $0.seats })
            }
            """#
        } diagnostics: {
            #"""
            import Graphs
            struct Trip: EdgeProtocol, Hashable {
                let source, destination: Int
                let seats: UInt
            }
            func read(_ graph: InlineGraph<Int, Trip>, _ flow: MaximumFlowResult<Int, Trip, UInt>) throws {
                _ = graph.costs(.edge(\.seats))
                try flow.verify(in: graph, from: 0, to: 1, capacity: .edge { $0.seats })
                _ = graph.costs(.value(\.seats))
                                 ˄
                                 ╰─ error: 'value' is unavailable: '.value(…)' reads the stored value of an EdgeValuedGraph. Use '.edge(…)' for a field on the edge descriptor.
                try flow.verify(in: graph, from: 0, to: 1, capacity: .value { $0.seats })
                                                                      ˄
                                                                      ╰─ error: 'value' is unavailable: '.value(…)' reads the stored value of an EdgeValuedGraph. Use '.edge(…)' for a field on the edge descriptor.
            }
            """#
        }
    }

    @Test func distinctReadersForIdenticalTypes() async {
        await assertCompilation {
            #"""
            import Graphs
            func read<G: EdgeValuedGraph & SendableMetatype>(_ graph: G) where G.EdgeDescriptor == G.Payload {
                _ = graph.costs(.value { $0 })
                _ = graph.costs(.edge { $0 })
                let stored: (@escaping (G.Payload) -> UInt) -> CostDefinition<G, UInt> = CostDefinition.value
                _ = graph.costs(stored { _ in 3 })
            }
            """#
        } diagnostics: {
            ""
        }
    }
}
