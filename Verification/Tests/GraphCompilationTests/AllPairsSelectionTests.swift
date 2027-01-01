import CompilationTesting
import CompletionTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct AllPairsSelectionTests {
    @Test func repeatSingleSourceStrategies() async throws {
        func client(_ query: String) -> String {
            """
            import Graphs
            func plan(_ roads: WeightedGraph<Int, UInt>) {
                \(query)
            }
            """
        }

        let choices = try completions(in: client("_ = roads.shortestPathsForAllPairs(using: .1️⃣)")).filter(\.isStaticMethod)
        let bfs = ("bfs()", "bfs()")
        #if !CORE_COMPLETIONS
            let factories = [
                bfs,
                ("bellmanFord()", "bellmanFord()"),
                ("bellmanFord(weight:)", "bellmanFord(weight: .unit)"),
                ("dial(maximumEdgeWeight:)", "dial(maximumEdgeWeight: 3)"),
                ("dial(maximumEdgeWeight:weight:)", "dial(maximumEdgeWeight: 3, weight: .uniform(1))"),
                ("dijkstra()", "dijkstra()"),
                ("dijkstra(weight:)", "dijkstra(weight: .unit)"),
                ("spfa()", "spfa()"),
                ("spfa(weight:)", "spfa(weight: .unit)"),
                ("uniformCostSearch()", "uniformCostSearch()"),
                ("uniformCostSearch(weight:)", "uniformCostSearch(weight: .unit)"),
                ("zeroOneBFS()", "zeroOneBFS()"),
                ("zeroOneBFS(weight:)", "zeroOneBFS(weight: .uniform(1))"),
            ]
        #else
            let factories = [bfs]
        #endif

        for (name, call) in factories {
            let help = try #require(choices.first { $0.name == name }?.documentation, "\(name)")
            let example = "shortestPathsForAllPairs(repeating: .\(call))"
            #expect(help.contains(example) && help.contains(".allPairs()"), "\(name)")
            await assertCompilation(message: name) {
                client(
                    """
                    _ = roads.\(example).shortestPaths(from: 0)?.path(to: 1)
                    _ = roads.shortestPathsForAllPairs(using: .\(call).allPairs()).path(from: 0, to: 1)
                    """
                )
            } diagnostics: {
                ""
            }
        }
    }
}
