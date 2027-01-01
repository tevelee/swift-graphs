import Graphs
import Testing

struct LazySettledPathTests {
    @Test func defaultSearchNeedsNoVertexListingAndSharesProgress() {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (v: Int) -> [Int] in
            opened.append(v)
            return v < 5 ? [v + 1] : []
        }
        let paths = graph.lazy.shortestPaths(from: 0)
        let copy = paths
        #expect(!paths.hasReached(1))
        #expect(opened.isEmpty)
        #expect(paths[2] == 2)
        #expect(copy.hasReached(1))
        let prefix = opened
        #expect(copy.path(to: 1)?.vertices == [0, 1])
        #expect(paths.distance(to: 2) == 2)
        #expect(opened == prefix)
        #expect(!opened.contains(5))
        #expect(copy[4] == 4)
        #expect(paths.hasReached(4))
        #expect(opened.filter { $0 == 0 }.count == 1)
        #expect(!graph.lazy.shortestPaths(from: 0).hasReached(1))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func weightedLookupSettlesTentativeLabelsAndKeepsObservers() {
            let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 1), (0, 2, 9), (1, 2, 2), (2, 3, 5)])
            var seen: [Int] = []
            let paths = graph.lazy.shortestPaths(from: 0, using: .dijkstra().observing(.vertexExamined) { seen.append($0) })
            #expect(seen.isEmpty)
            #expect(paths[1] == 1)
            #expect(seen == [0, 1])
            #expect(!paths.hasReached(2))
            #expect(paths[2] == 3)
            #expect(paths.path(to: 2)?.vertices == [0, 1, 2])
            #expect(seen == [0, 1, 2])
            #expect(graph.lazy.shortestPaths(from: 0)[2] == 1)
            #expect(graph.lazy.shortestPaths(from: 0, using: .uniformCostSearch())[2] == 3)
            #expect(paths[99] == nil)
            #expect(seen == [0, 1, 2, 3])
            #expect(paths[99] == nil)
            #expect(seen == [0, 1, 2, 3])
        }
    #endif
}
