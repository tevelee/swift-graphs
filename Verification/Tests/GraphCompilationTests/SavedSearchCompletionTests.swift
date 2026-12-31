import CompilationTesting
import CompletionTesting
import Foundation
import Testing

@Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
struct SavedSearchCompletionTests {
    @Test func oneModifierForEachChoiceOfPredecessors() async throws {
        let strategies: [String]
        #if CORE_COMPLETIONS
            strategies = ["bfs()"]
        #else
            strategies = [
                "bfs()", "dijkstra()", "uniformCostSearch()", "dial(maximumEdgeWeight: 1)", "zeroOneBFS()",
                "dijkstra(weight: .unit)", "uniformCostSearch(weight: .unit)",
                "dial(maximumEdgeWeight: 1, weight: .uniform(1))", "zeroOneBFS(weight: .uniform(1))",
            ]
        #endif

        for strategy in strategies {
            let client = """
                import Graphs
                func test(_ graph: WeightedGraph<Int, UInt>) {
                    let saved = graph.shortestPaths(from: 0, using: .\(strategy)1️⃣)
                    _ = saved.predecessors[1]
                }
                """
            let choices = try completions(in: client.replacingOccurrences(of: "1️⃣", with: ".1️⃣"))
            #expect(choices.filter { $0.name == "recordingAllPredecessors()" }.count == 1, "\(strategy)")
            for suffix in ["", ".recordingAllPredecessors()"] {
                await assertCompilation(message: strategy + suffix) {
                    client.replacingOccurrences(of: "1️⃣", with: suffix)
                } diagnostics: {
                    ""
                }
            }
        }
    }

    @Test func customStrategyWithBothResults() async {
        await assertCompilation {
            """
            import Graphs

            func save<S: SingleSourceShortestPathAlgorithm & SingleSourceAllShortestPathsAlgorithm>(
                _ strategy: S, in graph: S.Graph, from start: S.Graph.VertexDescriptor
            ) {
                typealias Vertex = S.Graph.VertexDescriptor
                typealias Edge = S.Graph.EdgeDescriptor
                let inferred = graph.shortestPaths(from: start, using: strategy)
                let _: ShortestPathsWithAllPredecessors<Vertex, Edge, S.Weight> = inferred
                let _: SingleSourceShortestPaths<Vertex, Edge, S.Weight> = graph.shortestPaths(from: start, using: strategy)
            }
            """
        } diagnostics: {
            ""
        }
    }
}
