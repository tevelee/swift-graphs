import CompilationTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct WeightedSearchDiagnosticTests {
    @Test func filteredAndObservedSearches() async {
        await assertCompilation {
            """
            import Graphs
            func run(_ graph: WeightedGraph<Int, UInt>) {
                _ = graph.search(from: 0, using: .dijkstra().excluding([2])).map(\\.currentVertex)
                _ = graph.searchStrategy(.aStar(heuristic: .uniform(UInt(0))).allowing { _, to in to != 2 })
                _ = graph.search(fromAnyOf: [0, 3], using: .uniformCostSearch(weight: .value).disallowing { from, _ in from == 2 })
                _ = graph.search(from: 0, using: .dijkstra(weight: .value).observing(.edgeRelaxed) { _ = $0.newCost })
                _ = graph.search(fromAnyOf: [0, 3], using: .dijkstra().excluding([2]).observing(.edgeRelaxed) { _ = $0.newCost })
                _ = graph.search(from: 0, using: .dial(maximumEdgeWeight: 3).observing(.edgeRelaxed) { _ = $0.newCost })
                _ = graph.search(fromAnyOf: [0, 3], using: .zeroOneBFS().observing(.edgeRelaxed) { _ = $0.newCost })
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.search(from: 0, using: .dijkstra().excluding([2])).map(\\.currentVertex)
                                                      ˄
                                                      ╰─ error: 'dijkstra()' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.searchStrategy(.aStar(heuristic: .uniform(UInt(0))).allowing { _, to in to != 2 })
                                              ˄
                                              ╰─ error: 'aStar(heuristic:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.search(fromAnyOf: [0, 3], using: .uniformCostSearch(weight: .value).disallowing { from, _ in from == 2 })
                                                                ˄
                                                                ╰─ error: 'uniformCostSearch(weight:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.search(from: 0, using: .dijkstra(weight: .value).observing(.edgeRelaxed) { _ = $0.newCost })
                                                      ˄
                                                      ╰─ error: 'dijkstra(weight:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.search(fromAnyOf: [0, 3], using: .dijkstra().excluding([2]).observing(.edgeRelaxed) { _ = $0.newCost })
                                                                ˄
                                                                ╰─ error: 'dijkstra()' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.search(from: 0, using: .dial(maximumEdgeWeight: 3).observing(.edgeRelaxed) { _ = $0.newCost })
                                                      ˄
                                                      ╰─ error: 'dial(maximumEdgeWeight:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.search(fromAnyOf: [0, 3], using: .zeroOneBFS().observing(.edgeRelaxed) { _ = $0.newCost })
                                                                ˄
                                                                ╰─ error: 'zeroOneBFS()' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }

    @Test func weightedSearchGoals() async {
        await assertCompilation {
            """
            import Graphs
            func run(_ graph: WeightedGraph<Int, UInt>) {
                _ = graph.shortestPath(from: 0, using: .dijkstra().excluding([2]).until { $0 == 1 })
                _ = graph.shortestDistance(from: 0, using: .uniformCostSearch(weight: .value).withinCost(3).stoppingAfterExpanding(2).until { $0 == 1 })
                _ = graph.shortestDistance(from: 0, using: .aStar(heuristic: .uniform(UInt(0))).allowing { _, to in to != 2 }.until { $0 == 1 })
                _ = graph.shortestPath(from: 0, using: .dijkstra(weight: .value).observing(.vertexExamined) { _ = $0 }.until { $0 == 1 })
            }
            """
        } diagnostics: {
            #if CORE_COMPLETIONS
                """
                import Graphs
                func run(_ graph: WeightedGraph<Int, UInt>) {
                    _ = graph.shortestPath(from: 0, using: .dijkstra().excluding([2]).until { $0 == 1 })
                                                            ˄
                                                            ╰─ error: 'dijkstra()' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.shortestDistance(from: 0, using: .uniformCostSearch(weight: .value).withinCost(3).stoppingAfterExpanding(2).until { $0 == 1 })
                                                                ˄
                                                                ╰─ error: 'uniformCostSearch(weight:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.shortestDistance(from: 0, using: .aStar(heuristic: .uniform(UInt(0))).allowing { _, to in to != 2 }.until { $0 == 1 })
                                                                ˄
                                                                ╰─ error: 'aStar(heuristic:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                    _ = graph.shortestPath(from: 0, using: .dijkstra(weight: .value).observing(.vertexExamined) { _ = $0 }.until { $0 == 1 })
                                                            ˄
                                                            ╰─ error: 'dijkstra(weight:)' is unavailable: \
                Enable the "Pathfinding" trait of swift-graphs in Package.swift.
                }
                """
            #else
                ""
            #endif
        }
    }
}
