import CompilationTesting
import CompletionTesting
import Foundation
import Testing

#if !CORE_COMPLETIONS
    @Suite(.compilation(flags: [.languageMode(.v6)], record: .never))
    struct BoundedCostTests {
        @Test(arguments: [
            "shortestPath(from: 0, to: 1, ",
            "shortestDistance(from: 0, to: 1, ",
            "shortestDistances(from: 0, ",
            "shortestPaths(from: 0, ",
            "allShortestPaths(from: 0, to: 1, ",
            "shortestPathsForAllPairs(",
            "search(from: 0, ",
            "search(fromAnyOf: [0], ",
        ])
        func costsFromEdgeValues(_ query: String) async throws {
            let client = """
                import Graphs
                struct Road {
                    let minutes: Int
                    let kind: String
                }
                func run(_ graph: WeightedGraph<Int, Road>) {
                    _ = graph.\(query)using: .1️⃣)
                }
                """
            let choices = try completions(in: client).filter(\.isStaticMethod)
            let adapter =
                query.hasPrefix("allShortestPaths")
                ? ".recordingAllPredecessors()"
                : query.hasPrefix("shortestPathsForAllPairs") ? ".allPairs()" : ""

            for (name, call) in [
                ("zeroOneBFS(weight:)", #"zeroOneBFS(weight: .value { $0.kind == "toll" ? 1 : 0 })"#),
                ("dial(maximumEdgeWeight:weight:)", #"dial(maximumEdgeWeight: 5, weight: .value(\.minutes))"#),
            ] {
                #expect(choices.contains { $0.name == name })
                await assertCompilation(message: query + name) {
                    client.replacingOccurrences(of: "1️⃣", with: call + adapter)
                } diagnostics: {
                    ""
                }
            }
        }
    }
#endif
