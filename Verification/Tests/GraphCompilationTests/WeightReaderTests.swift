import CompilationTesting
import CompletionTesting
import Foundation
import Testing

#if !CORE_COMPLETIONS
    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct WeightReaderTests {
        @Test func recordAndUnitCosts() async throws {
            let client = #"""
                import Graphs
                struct Ride { let minutes: UInt }
                func route(_ rides: WeightedGraph<Int, Ride>) {
                    _ = rides.shortestPath(from: 0, to: 1, using: .1️⃣)
                }
                """#
            let menu = try completions(in: client).filter { ["dijkstra", "uniformCostSearch", "bidirectionalDijkstra"].contains($0.baseName) }
            for strategy in ["dijkstra", "uniformCostSearch", "bidirectionalDijkstra"] {
                for (suffix, reader) in [("()", ".unit"), ("(weight:)", #".value(\.minutes)"#)] {
                    let name = strategy + suffix
                    #expect(menu.contains { $0.name == name && $0.documentation?.contains("weight: " + reader) == true })
                    await assertCompilation(message: name) {
                        client.replacingOccurrences(of: "1️⃣", with: "\(strategy)(weight: \(reader))")
                    } diagnostics: {
                        ""
                    }
                }
            }
        }

        @Test func completeTheStrategyChain() async throws {
            for (query, adapter) in [
                ("allShortestPaths(from: 0, to: 1, ", "recordingAllPredecessors()"),
                ("shortestPathsForAllPairs(", "allPairs()"),
                ("traverse(from: 0, ", "traversal()"),
            ] {
                let client = """
                    import Graphs
                    func route(_ rides: WeightedGraph<Int, String>) {
                        _ = rides.\(query)using: .1️⃣)
                    }
                    """
                let choices = try completions(in: client)
                for strategy in ["dijkstra", "uniformCostSearch"] {
                    #expect(choices.contains { $0.name == strategy + "()" && $0.documentation?.contains(adapter) == true })
                    await assertCompilation(message: strategy + " " + adapter) {
                        client.replacingOccurrences(of: "1️⃣", with: "\(strategy)(weight: .unit).\(adapter)")
                    } diagnostics: {
                        ""
                    }
                }
            }
        }
    }
#endif

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct NumericCostReaderTests {
    @Test func checkedWeightExplainsTheResultType() throws {
        let client = """
            import Graphs
            func run(_ roads: WeightedGraph<Int, Int>) {
                _ = roads.costs(.1️⃣)
            }
            """
        let choices = try completions(in: client).filter { $0.baseName == "nonnegative" }
        #expect(choices.map(\.name) == ["nonnegative(:)"])
        #expect(choices.first?.documentation?.contains("Nonnegative<Value>") == true)
    }

    @Test func savedFlowTakesTheCapacityItself() async {
        await assertCompilation {
            """
            import Graphs
            func verify(_ roads: WeightedGraph<Int, Int>, _ flow: MaximumFlowResult<Int, KeyedEdge<Int>, Int>) throws {
                let weights = roads.costs(.nonnegative(.value))
                let _: ComputedPropertyMap<KeyedEdge<Int>, Nonnegative<Int>> = weights
                try flow.verify(in: roads, from: 0, to: 1, capacity: .value)
                try flow.verify(in: roads, from: 0, to: 1, capacity: .nonnegative(.value))
            }
            """
        } diagnostics: {
            """
            import Graphs
            func verify(_ roads: WeightedGraph<Int, Int>, _ flow: MaximumFlowResult<Int, KeyedEdge<Int>, Int>) throws {
                let weights = roads.costs(.nonnegative(.value))
                let _: ComputedPropertyMap<KeyedEdge<Int>, Nonnegative<Int>> = weights
                try flow.verify(in: roads, from: 0, to: 1, capacity: .value)
                try flow.verify(in: roads, from: 0, to: 1, capacity: .nonnegative(.value))
                                                                      ˄
                                                                      ╰─ error: 'nonnegative' is unavailable: '.nonnegative(…)' wraps a weight for searches such as Dijkstra. Pass the inner reader directly when the cost or capacity expects the number itself.
            }
            """
        }
    }

    #if !CORE_COMPLETIONS
        @Test func bellmanFordTakesTheDistanceItself() async {
            await assertCompilation {
                """
                import Graphs
                func route(_ roads: WeightedGraph<Int, Int>) {
                    _ = roads.shortestDistance(from: 0, to: 1, using: .dijkstra(weight: .nonnegative(.value)))
                    _ = roads.shortestDistance(from: 0, to: 1, using: .bellmanFord(weight: .value))
                    _ = roads.shortestDistance(from: 0, to: 1, using: .bellmanFord(weight: .nonnegative(.value)))
                }
                """
            } diagnostics: {
                """
                import Graphs
                func route(_ roads: WeightedGraph<Int, Int>) {
                    _ = roads.shortestDistance(from: 0, to: 1, using: .dijkstra(weight: .nonnegative(.value)))
                    _ = roads.shortestDistance(from: 0, to: 1, using: .bellmanFord(weight: .value))
                    _ = roads.shortestDistance(from: 0, to: 1, using: .bellmanFord(weight: .nonnegative(.value)))
                                                                                            ˄
                                                                                            ╰─ error: 'nonnegative' is unavailable: '.nonnegative(…)' wraps a weight for searches such as Dijkstra. Pass the inner reader directly when the cost or capacity expects the number itself.
                }
                """
            }
        }
    #endif
}
