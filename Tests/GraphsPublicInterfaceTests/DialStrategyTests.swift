import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func boundedFrontiersShareSettledPathsAndSkipStaleOffers() {
        let graph = WeightedGraph<Int, Int>(vertices: [4]) {
            (0, 1, 1)
            (0, 2, 0)
            (2, 1, 0)
            (1, 3, 1)
            (2, 0, 0)
        }
        let visits = graph.search(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .value))
        #expect(visits.map(\.currentVertex) == [0, 2, 1, 3])
        #expect(visits.settledPaths().path(to: 3)?.vertices == [0, 2, 1, 3])
        #expect(graph.shortestPath(from: 0, to: 3, using: .dial(maximumEdgeWeight: 1, weight: .value))?.vertices == [0, 2, 1, 3])
        #expect(graph.shortestDistance(from: 0, to: 1, using: .dial(maximumEdgeWeight: 1, weight: .value)) == 0)
        #expect(graph.shortestPaths(from: 0, using: .dial(maximumEdgeWeight: 1, weight: .value)).distance(to: 4) == .infinite)
        #expect(graph.shortestDistances(from: 0, using: .zeroOneBFS(weight: .value)) == [0: 0, 1: 0, 2: 0, 3: 1])
        #expect(graph.search(from: 0, using: .zeroOneBFS(weight: .value)).map(\.currentVertex) == [0, 2, 1, 3])
        #expect(graph.shortestPath(from: 0, until: { $0 == 1 }, using: .zeroOneBFS(weight: .value))?.vertices == [0, 2, 1])
    }

    @Test func dialWrapsBucketsAndStopsOnTheFirstGoal() {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 3)
            (0, 2, 1)
            (2, 1, 1)
            (1, 3, 3)
            (3, 4, 3)
        }
        var seen: [Int] = []
        let distance = graph.shortestDistance(
            from: 0,
            until: { $0 == 1 },
            using: .dial(maximumEdgeWeight: 3, weight: .value).observing(.vertexExamined) { seen.append($0) }
        )
        #expect(distance == 2)
        #expect(seen == [0, 2, 1])
        #expect(graph.shortestDistances(from: 0, using: .dial(maximumEdgeWeight: 3, weight: .value))[4] == 8)
        #expect(graph.shortestPathsForAllPairs(using: .dial(maximumEdgeWeight: 3, weight: .value).allPairs()).distance(from: 0, to: 4) == .finite(8))
    }
#endif
