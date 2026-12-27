import Graphs
import Testing

struct CentralityNormalizationTests {
    @Test func unorderedScoresCannotProduceARanking() {
        let scores: [Int: Double] = [0: .nan, 1: 1, 2: 2]
        for result in [
            CentralityResult(values: scores),
            CentralityResult(values: scores, vertices: [0, 1, 2]),
            CentralityResult(values: [0: .infinity, 1: .nan, 2: -.infinity]),
            CentralityResult(values: [0: .nan]),
        ] {
            #expect(!result.isComplete)
            #expect(result.values.isEmpty && result.normalizedValues.isEmpty)
            #expect(result.verticesByCentrality().isEmpty)
            #expect(result.mostCentralVertex() == nil)
        }
    }

    @Test func oppositeFiniteExtremesKeepTheirOrder() {
        let extreme = Double.greatestFiniteMagnitude
        let result = CentralityResult(values: [0: -extreme, 1: 0, 2: extreme])
        #expect(result.isComplete)
        #expect(result.normalizedValues == [0: 0, 1: 0.5, 2: 1])
        #expect(result.verticesByCentrality() == [2, 1, 0])
    }

    @Test func infiniteExtremesKeepRawValuesAndRankOrder() {
        let scores: [Int: Double] = [0: -.infinity, 1: -3, 2: 5, 3: .infinity, 4: .infinity]
        let result = CentralityResult(values: scores, vertices: 0 ... 4)
        #expect(result.values == scores)
        #expect(result.normalizedValues == [0: 0, 1: 0.5, 2: 0.5, 3: 1, 4: 1])
        #expect(result.verticesByCentrality() == [3, 4, 2, 1, 0])
        #expect(result.mostCentralVertex() == 3)
    }

    @Test(arguments: [-Double.infinity, Double.infinity])
    func oneInfiniteExtreme(_ extreme: Double) {
        let result = CentralityResult(values: [0: extreme, 1: -1, 2: 2])
        let finite = extreme < 0 ? 1.0 : 0.0
        #expect(result.normalizedValues == [0: 1 - finite, 1: finite, 2: finite])
        let equal = CentralityResult(values: [0: extreme, 1: extreme])
        #expect(equal.normalizedValues == [0: 0, 1: 0])
    }

    #if !GRAPHS_USES_TRAITS || (GRAPHS_ANALYSIS && GRAPHS_PATHFINDING)
        @Test func finiteDistancesCanOverflowReciprocalScores() {
            let graph = WeightedGraph<Int, Double> {
                (0, 1, Double.leastNonzeroMagnitude)
                (1, 0, 1)
            }
            let closeness = graph.centrality(using: .closeness(using: .dijkstra(weight: .nonnegative(.value))))
            let harmonic = graph.centrality(using: .harmonic(using: .dijkstra(weight: .nonnegative(.value))))
            for result in [closeness, harmonic] {
                #expect(result.values == [0: .infinity, 1: 1])
                #expect(result.normalizedCentrality(for: 0) == 1)
                #expect(result.normalizedCentrality(for: 1) == 0)
            }
        }
    #endif
}
