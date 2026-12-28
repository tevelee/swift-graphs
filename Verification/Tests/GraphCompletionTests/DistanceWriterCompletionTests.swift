import CompletionTesting
import Testing

@Suite(.completion(imports: ["Graphs"], record: .never))
struct DistanceWriterCompletionTests {
    @Test func eachStrategyOffersOneMapResultWithAndWithoutObservation() throws {
        var strategies = [
            "BreadthFirstSearch<G>", "ContextualBreadthFirstSearch<G>",
            "ObservedAlgorithm<BreadthFirstSearch<G>>", "DistanceProjection<BreadthFirstSearch<G>>",
        ]
        #if !CORE_COMPLETIONS
            strategies += ["Dijkstra<G, UInt>", "UniformCostSearch<G, UInt>", "Dial<G>", "BellmanFord<G, Int>"]
        #endif
        for strategy in strategies {
            let client = """
                typealias G = WeightedGraph<Int, UInt>
                func run(_ strategy: \(strategy)) { _ = strategy.1️⃣ }
                """
            let readers = try completions(in: client).filter { $0.baseName == "shortestDistances" && $0.typeName != "Bool" }
            #expect(
                readers.map(\.name).sorted() == [
                    "shortestDistances(from:in:storingIn:)",
                    "shortestDistances(from:in:storingIn:observation:)",
                ],
                "Expected one map result per call on \(strategy)"
            )
        }
    }
}
