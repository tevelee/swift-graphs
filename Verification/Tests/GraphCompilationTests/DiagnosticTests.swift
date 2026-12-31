import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct DiagnosticTests {
    @Test func mapClosure() async {
        await assertCompilation {
            """
            import Graphs
            let numbers = [1, 2, 3]
            let result = numbers.map { $0.missingProperty }
            """
        } diagnostics: {
            """
            import Graphs
            let numbers = [1, 2, 3]
            let result = numbers.map { $0.missingProperty }
                                          ˄
                                          ╰─ error: value of type 'Int' has no member 'missingProperty'
            """
        }
    }

    @Test func missingIncomingEdges() async {
        await assertCompilation {
            """
            import Graphs
            func test(_ graph: InlineGraph<Int, SimpleEdge<Int>>) {
                _ = graph.reversed()
            }
            """
        } diagnostics: {
            """
            import Graphs
            func test(_ graph: InlineGraph<Int, SimpleEdge<Int>>) {
                _ = graph.reversed()
                          ˄
                          ╰─ error: 'reversed()' is unavailable: This graph lists only outgoing edges. Call 'indexingIncomingEdges()' first.
            }
            """
        }
    }

    @Test func propertyMapRequiresSendableValues() async {
        await assertCompilation {
            """
            import Graphs
            final class Box {}
            func send<T: Sendable>(_: T.Type) {}
            func test() {
                send(DictionaryPropertyMap<Int, Box>.self)
            }
            """
        } diagnostics: {
            """
            import Graphs
            final class Box {}
                        ˄
                        ╰─ note: class 'Box' does not conform to the 'Sendable' protocol
            func send<T: Sendable>(_: T.Type) {}
            func test() {
                send(DictionaryPropertyMap<Int, Box>.self)
                ˄
                ╰─ error: type 'Box' does not conform to the 'Sendable' protocol
            }
            """
        }
    }

    #if CORE_COMPLETIONS
        @Test func pathfindingDisabled() async {
            await assertCompilation {
                """
                import Graphs
                func test(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.fromAnyOf([0, 1]).search(using: .dijkstra())
                }
                """
            } diagnostics: {
                """
                import Graphs
                func test(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.fromAnyOf([0, 1]).search(using: .dijkstra())
                                                               ˄
                                                               ╰─ error: 'dijkstra()' is unavailable: Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                }
                """
            }
        }
    #else
        @Test func multiSourceCostRequiresANonnegativeWeight() async {
            await assertCompilation {
                """
                import Graphs
                func test<W>(_ graph: WeightedGraph<Int, UInt>, cost: CostDefinition<WeightedGraph<Int, UInt>, W>) {
                    _ = graph.fromAnyOf([0]).shortestPath(to: 1, weight: cost)
                }
                """
            } diagnostics: {
                """
                import Graphs
                func test<W>(_ graph: WeightedGraph<Int, UInt>, cost: CostDefinition<WeightedGraph<Int, UInt>, W>) {
                    _ = graph.fromAnyOf([0]).shortestPath(to: 1, weight: cost)
                                             ˄
                                             ╰─ error: instance method 'shortestPath(to:weight:)' requires that 'W' conform to 'NonnegativeWeight'
                }
                """
            }
        }

        @Test func signedWeights() async {
            await assertCompilation {
                """
                import Graphs
                func test(_ graph: WeightedGraph<Int, Double>) {
                    _ = graph.shortestPath(from: 0, to: 1, weight: .value)
                }
                """
            } diagnostics: {
                """
                import Graphs
                func test(_ graph: WeightedGraph<Int, Double>) {
                    _ = graph.shortestPath(from: 0, to: 1, weight: .value)
                              ˄
                              ╰─ error: conformance of 'Double' to 'NonnegativeWeight' is unavailable: Weights of this type can be negative. Wrap a known nonnegative cost in '.nonnegative(_:)', as in '.nonnegative(.value)' for stored weights.
                }
                """
            }
        }
    #endif
}
