import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    @Test func oneDAGStrategySelectsEitherExtremeAndIgnoresIrrelevantCycles() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 5)
            (0, 1, 7)
            (1, 2, -9)
            (0, 2, 1)
            (0, 3, 0)
            (3, 3, 0)
        }
        let strategy = DAGPaths<WeightedGraph<Int, Int>, Int>(weight: .value)
        let shortest = graph.shortestPath(from: 0, to: 2, using: strategy)
        #expect(shortest?.edges.map { graph[$0] } == [5, -9])
        #expect(graph.longestPath(from: 0, to: 2, using: strategy)?.vertices == [0, 2])
        #expect(graph.pathCount(from: 0, to: 2) == 3)
        #expect(graph.shortestPath(from: 0, to: 3, using: .dag(weight: .value)) == nil)
        #expect(graph.longestPath(from: 0, to: 3, using: .dag(weight: .value)) == nil)
        #expect(graph.shortestPath(from: 2, to: 0, using: strategy) == nil)
        #expect(graph.shortestPath(from: 2, to: 2, using: strategy)?.vertices == [2])
    }

    @Test func dagOrdersOutOfRangePrefixesWithoutWrapping() {
        let graph = WeightedGraph<Int, Int8> {
            (0, 1, 125)
            (1, 2, 10)
            (0, 2, 120)
            (2, 3, -100)
        }
        #expect(graph.shortestPath(from: 0, to: 3, using: .dag(weight: .value))?.vertices == [0, 2, 3])
        #expect(graph.longestPath(from: 0, to: 3, using: .dag(weight: .value))?.vertices == [0, 1, 2, 3])
    }
#endif
