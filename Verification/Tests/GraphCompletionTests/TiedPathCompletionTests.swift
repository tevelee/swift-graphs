import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct TiedPathCompletionTests {
    @Test func bfsOffersOneWayToKeepTies() throws {
        for query in [
            "allShortestPaths(from: 0, to: 1",
            "allShortestPaths(from: 0, until: { $0 == 1 }",
            "shortestPathSequence(from: 0, to: 1",
            "lazy.allShortestPaths(from: 0, to: 1",
        ] {
            for strategy in [".bfs()", ".bfs().withinHops(3)"] {
                let code = """
                    func test(_ graph: WeightedGraph<Int, UInt>) {
                        _ = graph.\(query), using: \(strategy).1️⃣)
                    }
                    """
                let choices = try completions(in: code).filter { $0.module == "Graphs" }
                #expect(choices.filter { $0.name == "recordingAllPredecessors()" }.count == 1, "\(query), using: \(strategy)")
                #expect(!choices.contains { $0.name == "allPairs()" || $0.name == "distancesOnly()" })
            }
        }
    }
}
