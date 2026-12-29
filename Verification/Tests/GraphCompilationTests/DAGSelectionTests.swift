import CompilationTesting
import CompletionTesting
import Foundation
import Testing

#if !CORE_COMPLETIONS
    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct DAGSelectionTests {
        @Test func selectACostForEdgeLabels() async throws {
            for query in ["shortestPath(from: 0, to: 1", "longestPath(from: 0, to: 1", "shortestDistances(from: 0"] {
                let client = """
                    import Graphs
                    func plan(_ trips: WeightedGraph<Int, String>) {
                        _ = trips.\(query), using: .1️⃣)
                    }
                    """
                let choices = try completions(in: client).filter { $0.baseName == "dag" }
                #expect(choices.contains { $0.name == "dag()" && $0.documentation?.contains(".dag(weight:)") == true })
                #expect(choices.contains { $0.name == "dag(weight:)" })
                let receiver = query.hasPrefix("shortestDistances") ? "trips.acyclicView()?." : "trips."
                await assertCompilation(message: query) {
                    client.replacingOccurrences(of: "trips.", with: receiver)
                        .replacingOccurrences(of: "1️⃣", with: #"dag(weight: .value { $0 == "credit" ? -5 : 3 })"#)
                } diagnostics: {
                    ""
                }
            }
        }

        @Test func suggestCheckingTheOrderBeforeComputingDistances() async {
            await assertCompilation {
                """
                import Graphs
                func plan(_ trips: WeightedGraph<Int, Int>) {
                    var costs = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
                    _ = trips.shortestDistances(from: 0, using: .dag())
                    _ = trips.shortestDistances(from: 0, storingIn: &costs, using: .dag(weight: .value).observing { _ in })
                }
                """
            } diagnostics: {
                """
                import Graphs
                func plan(_ trips: WeightedGraph<Int, Int>) {
                    var costs = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
                    _ = trips.shortestDistances(from: 0, using: .dag())
                              ˄
                              ╰─ error: 'shortestDistances(from:using:)' is unavailable: \
                DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.
                    _ = trips.shortestDistances(from: 0, storingIn: &costs, using: .dag(weight: .value).observing { _ in })
                              ˄
                              ╰─ error: 'shortestDistances(from:storingIn:using:)' is unavailable: \
                DAG distances require a TopologicallyOrderedGraph. Check for cycles with 'acyclicView()' first.
                }
                """
            }
        }

        @Test func distinguishRoutesFromDistanceMaps() async throws {
            for query in ["shortestPath(from: 0, to: 1", "longestPath(from: 0, to: 1", "shortestDistances(from: 0"] {
                let client = """
                    import Graphs
                    func plan(_ trips: WeightedGraph<Int, Int>) {
                        _ = trips.\(query), using: .1️⃣)
                    }
                    """
                let choices = try completions(in: client).filter { $0.baseName == "dag" }
                let needsOrder = query.hasPrefix("shortestDistances")
                let hint = needsOrder ? "acyclicView()" : "between the endpoints"
                for (name, call) in [("dag()", "dag()"), ("dag(weight:)", "dag(weight: .value)")] {
                    #expect(choices.contains { $0.name == name && $0.documentation?.contains(hint) == true })
                    await assertCompilation(message: query + " " + name) {
                        client.replacingOccurrences(of: "1️⃣", with: call)
                            .replacingOccurrences(of: "trips.", with: needsOrder ? "trips.acyclicView()?." : "trips.")
                    } diagnostics: {
                        ""
                    }
                }
            }
        }
    }
#endif
