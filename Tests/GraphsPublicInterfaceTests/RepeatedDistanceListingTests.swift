import Graphs
import Testing

struct RepeatedDistanceListingTests {
    @Test func repeatedVerticesShareOneDistanceSlot() throws {
        let graph = LazyIncidenceGraph { (vertex: Int) in
            vertex < 2 ? [vertex + 1] : []
        }.withVertices([2, 0, 1, 0, 3, 2])
        let paths = graph.shortestPaths(from: 0, using: .bfs())
        let row = try #require(graph.lazy.shortestPathsForAllPairs(repeating: .bfs()).first { $0.source == 0 })
        for saved in [paths, row] {
            #expect(saved.isComplete)
            #expect(saved.distances == [0: .finite(0), 1: .finite(1), 2: .finite(2), 3: .infinite])
            #expect(saved.path(to: 2, in: graph)?.edges.count == 2)
            #expect(saved.bound(to: graph).tree() == nil)
            #expect(saved.bound(to: graph).makePredecessorGraph() == nil)
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension RepeatedDistanceListingTests {
        @Test(arguments: [false, true])
        func allPairsReadsEachDistinctSourceInFirstEncounterOrder(johnson: Bool) {
            var opened: [Int] = []
            let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
                opened.append(vertex)
                return vertex < 2 ? [vertex + 1] : []
            }.withVertices([2, 0, 1, 0, 3, 2])
            let table =
                johnson
                ? graph.shortestPathsForAllPairs(using: .johnson(weight: .uniform(1)))
                : graph.shortestPathsForAllPairs(using: .floydWarshall(weight: .uniform(1)))
            #expect(opened == [2, 0, 1, 3])
            #expect(table.distances.count == 4)
            for source in 0 ... 3 {
                for destination in 0 ... 3 {
                    let reachable = source == destination || (source < destination && destination <= 2)
                    let expected: Cost<Int> = reachable ? .finite(destination - source) : .infinite
                    #expect(table.distances[source]?[destination] == expected)
                }
            }
            #expect(table.path(from: 0, to: 2, in: graph)?.edges.count == 2)
        }
    }
#endif
