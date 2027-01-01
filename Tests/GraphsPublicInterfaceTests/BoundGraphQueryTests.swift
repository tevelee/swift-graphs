import Graphs
import Testing

struct BoundGraphQueryTests {
    @Test func oneQueryReusesItsGraphAndSearch() {
        var creations = 0
        var examined: [Int] = []
        func makeGraph() -> InlineGraph<Int, SimpleEdge<Int>> {
            creations += 1
            return InlineGraph(vertices: 0 ... 4, edges: [(0, 1), (1, 2), (2, 3)])
        }

        let paths = makeGraph().shortestPaths(from: 0, using: .bfs().observing(.vertexExamined) { examined.append($0) })
        #expect(examined == [0, 1, 2, 3])
        #expect(paths.distance(to: 3) == .finite(3))
        #expect(!paths.hasPath(to: 4))
        #expect(paths.shortestPath(where: { $0 > 1 })?.vertices == [0, 1, 2])
        #expect(paths.tree()?.path(to: 3)?.edges == paths.path(to: 3)?.edges)
        #expect(paths.unbound.distances[4] == .infinite)
        #expect(creations == 1)
        #expect(examined == [0, 1, 2, 3])
    }

    @Test func directAndLazyRowsKeepTheSameRoute() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let route = try #require(graph.shortestPaths(from: 0).path(to: 2))
        let lazyRows = graph.lazy.shortestPathsForAllPairs(repeating: .bfs())
        #expect(lazyRows.first { $0.source == 0 }?.path(to: 2) == route)
        #expect(graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors()).allPaths(to: 2) == [route])
        let first = graph.lazy.shortestPathsForAllPairs().first { $0.source == 0 }
        #expect(first?.tree()?.path(to: 2) == route)
    }

    @Test func tiedRoutesKeepParallelEdgesAndMaps() {
        let graph = WeightedGraph<Int, UInt>(edges: [(0, 1, 2), (0, 1, 1), (1, 2, 1)])
        let ties = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
        #expect(ties.distanceMap[2] == .finite(2))
        #expect(ties.predecessorMap[1] == Array(graph.outgoingEdges(of: 0)))
        #expect(ties.pathCount(to: 2) == 2)
        #expect(ties.paths(to: 2).map(\.edges) == ties.unbound.allPaths(to: 2, in: graph).map(\.edges))
        let limited = graph.shortestPaths(from: 0, using: .bfs().stoppingAfterExpanding(1).recordingAllPredecessors())
        #expect(!limited.isComplete && limited.distanceMap[0] == nil && limited.predecessorMap[1] == nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func storedCostsAndHopCountsAreDistinct() {
            let graph = WeightedGraph<Int, UInt>(edges: [(0, 2, 9), (0, 1, 1), (1, 2, 1)])
            #expect(graph.shortestPaths(from: 0).path(to: 2)?.vertices == [0, 2])
            let costs = graph.shortestPaths(from: 0, weight: .value)
            #expect(costs.path(to: 2)?.vertices == [0, 1, 2])
            #expect(costs.unbound.distances == graph.shortestPaths(from: 0, using: .dijkstra()).distances)
            let tied = graph.shortestPaths(from: 0, using: .dijkstra().recordingAllPredecessors())
            #expect(tied.pathCount(to: 2) == 1)
        }
    #endif
}
