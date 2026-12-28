import CompilationTesting
import CompletionTesting
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct SearchFactoryTests {
    private func check(_ weight: String, factories: [(name: String, call: String)]) async throws {
        func client(_ factory: String) -> String {
            """
            import Graphs
            func test(_ graph: WeightedGraph<Int, \(weight)>) {
                _ = graph.search(fromAnyOf: [0, 1], using: .\(factory))
            }
            """
        }

        let choices = try completions(in: client("1️⃣")).filter(\.isStaticMethod).map(\.name)
        #expect(!choices.contains { $0.hasPrefix("aStar(") || $0.hasPrefix("dfs(") || $0.hasPrefix("bellmanFord(") })
        for factory in factories {
            #expect(choices.contains(factory.name))
            await assertCompilation(message: factory.call) {
                client(factory.call) + """

                func route<A: MultiSourceSearchAlgorithm & ShortestPathAlgorithm>(_ strategy: A)
                where A.Graph == WeightedGraph<Int, \(weight)> {}
                func cost<A: MultiSourceSearchAlgorithm & ShortestDistanceAlgorithm>(_ strategy: A)
                where A.Graph == WeightedGraph<Int, \(weight)> {}
                func check() {
                    route(.\(factory.call))
                    cost(.\(factory.call))
                }
                """
            } diagnostics: { "" }
        }
    }

    @Test func unweighted() async throws {
        try await check("UInt", factories: [
            ("bfs()", "bfs()"),
            ("breadthFirst()", "breadthFirst()"),
        ])
    }

    #if !CORE_COMPLETIONS
        @Test func nonnegativeWeights() async throws {
            try await check("UInt", factories: [
                ("dijkstra()", "dijkstra()"),
                ("dijkstra(weight:)", "dijkstra(weight: .value)"),
                ("uniformCostSearch()", "uniformCostSearch()"),
                ("uniformCostSearch(weight:)", "uniformCostSearch(weight: .value)"),
            ])
        }

        @Test func unsignedBoundedWeights() async throws {
            try await check("UInt", factories: [
                ("dial(maximumEdgeWeight:)", "dial(maximumEdgeWeight: 1)"),
                ("zeroOneBFS()", "zeroOneBFS()"),
                ("dial(maximumEdgeWeight:weight:)", "dial(maximumEdgeWeight: 1, weight: .uniform(1))"),
                ("zeroOneBFS(weight:)", "zeroOneBFS(weight: .uniform(1))"),
            ])
        }

        @Test func boundedWeights() async throws {
            try await check("Int", factories: [
                ("dial(maximumEdgeWeight:)", "dial(maximumEdgeWeight: 1)"),
                ("dial(maximumEdgeWeight:weight:)", "dial(maximumEdgeWeight: 1, weight: .value)"),
                ("zeroOneBFS()", "zeroOneBFS()"),
                ("zeroOneBFS(weight:)", "zeroOneBFS(weight: .value)"),
            ])
        }
    #endif
}
