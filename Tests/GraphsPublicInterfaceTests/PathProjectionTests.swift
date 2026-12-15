import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func yenStrategyAnswersBothPathQueries() {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2)])
        let yen = Yen<InlineGraph<Int, SimpleEdge<Int>>, UInt>(edgeWeight: .unit)
        var found: [[Int]] = []
        let observed = yen.observing { event in
            if case .pathFound(let path) = event { found.append(path.vertices) }
        }
        let first = graph.shortestPath(from: 0, to: 2, using: observed)
        #expect(found == [[0, 2]])
        let alternatives = graph.kShortestPaths(from: 0, to: 2, k: 2, using: yen)
        #expect(first?.edges == alternatives.first?.edges)
        #expect(alternatives.map(\.vertices) == [[0, 2], [0, 1, 2]])
        #expect(graph.shortestPath(from: 2, to: 0, using: yen) == nil)
    }

    @Test func bellmanFordPointQueryForwardsOneSearchAndPreservesParallelEdges() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 4)
            (0, 1, -2)
            (1, 2, 1)
            (0, 2, 0)
        }
        let strategy = BellmanFordShortestPath<WeightedGraph<Int, Int>, Int>(weight: .value)
        var examined = [Int]()
        let observed = strategy.observing(.edgeExamined) { examined.append(graph[$0]) }
        let saved = graph.shortestPaths(from: 0, using: observed)
        let expected = examined
        examined.removeAll()
        let path = graph.shortestPath(from: 0, to: 2, using: observed)
        #expect(path?.edges.map { graph[$0] } == [-2, 1])
        #expect(path?.edges == saved.path(to: 2, in: graph)?.edges)
        #expect(!expected.isEmpty)
        #expect(examined == expected)
    }

    @Test func projectOneRouteFromAllPairsOrSingleSourceStrategies() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, -2)
            (1, 2, 1)
            (0, 2, 5)
        }
        let weights = CostDefinition<WeightedGraph<Int, Int>, Int>.value
        let floyd = FloydWarshallAllPairs(weight: weights)
        let johnson = Johnson(edgeWeight: weights)
        var starts = 0
        let observed = johnson.observing { event in
            if case .dijkstraStarted = event { starts += 1 }
        }
        #expect(graph.shortestPath(from: 0, to: 2, using: observed)?.vertices == [0, 1, 2])
        #expect(starts == 3)
        #expect(graph.shortestPathsForAllPairs(using: johnson).distance(from: 0, to: 2) == .finite(-1))
        #expect(graph.shortestPath(from: 0, to: 2, using: floyd)?.vertices == [0, 1, 2])
        #expect(graph.shortestPathsForAllPairs(using: floyd).distance(from: 0, to: 2) == .finite(-1))
        #expect(graph.shortestPath(from: 0, to: 2, using: .spfa(weight: weights))?.vertices == [0, 1, 2])
        #expect(graph.shortestPath(from: 2, to: 0, using: .bellmanFord(weight: weights)) == nil)
    }
#endif
