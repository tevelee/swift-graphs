import Graphs
import Testing

struct VisitTransformationTests {
    private func check<S: LazySequenceProtocol>(_ results: S) {
        var mapped = 0
        let prefix = results.map { _ in
            mapped += 1
            return mapped
        }.prefix(1)
        #expect(mapped == 0)
        #expect(Array(prefix) == [1])
        #expect(mapped == 1)
    }

    @Test func searchesDeferWorkAcrossObservationAndFiltering() {
        let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
        check(graph.search(from: 0))
        check(graph.search(from: 0, using: .bfs()))
        check(graph.search(from: 0, using: .iterativelyDeepeningDFS(maxDepth: 3)))
        check(graph.search(fromAnyOf: [0, 3]))
        var examined: [Int] = []
        let next = graph.search(from: 0, using: .bfs())
            .observing(.vertexExamined) { examined.append($0) }
            .filter { $0.currentVertex != 0 }
            .map(\.currentVertex)
            .prefix(1)
        #expect(examined.isEmpty)
        #expect(Array(next) == [1])
        #expect(examined == [0, 1])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedVisitsAndBothPathStrategiesTransformOnDemand() {
            let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 1), (1, 2, 1), (0, 2, 1)])
            check(graph.search(from: 0, using: .dijkstra()))
            check(graph.search(from: 0, using: .uniformCostSearch()))
            check(graph.search(from: 0, using: .aStar(weight: .value, heuristic: .uniform(0))))
            check(graph.search(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .uniform(1))))
            check(graph.search(from: 0, using: .zeroOneBFS(weight: .uniform(1))))
            check(graph.allPaths(from: 0, to: 2))
            check(graph.allPaths(from: 0, to: 2, using: .yen()))
        }
    #endif
}
