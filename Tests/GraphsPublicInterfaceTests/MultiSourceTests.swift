import Graphs
import Testing

@Test func breadthFirstRootsAreSeededOnceBeforeExpansion() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2), (3, 2), (3, 4)])
    var seen: [Int] = []
    let visits = graph.search(fromAnyOf: [3, 3, 0], using: .bfs().observing(.vertexDiscovered) { seen.append($0) })
    #expect(seen.isEmpty)
    let routes = visits.settledPaths()
    #expect(routes.path(to: 1)?.vertices == [0, 1])
    #expect(routes.path(to: 2)?.vertices == [3, 2])
    #expect(seen == [3, 0, 2, 4, 1])
    #expect(visits.map(\.origin) == [3, 0, 3, 3, 0])
    #expect(graph.shortestDistances(fromAnyOf: [3, 0], using: .bfs().withinHops(0)) == [3: 0, 0: 0])
    #expect(graph.search(fromAnyOf: [3, 0], using: .bfs().stoppingAfterDiscovering(1)).map(\.currentVertex) == [3])
    #expect(graph.search(fromAnyOf: [], using: .bfs()).map(\.currentVertex).isEmpty)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    @Test func nearestWeightedRootCanChangeUntilSettlement() {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 9)
            (3, 2, 1)
            (2, 1, 0)
            (1, 4, 1)
        }
        let visits = graph.search(fromAnyOf: [0, 3, 0], using: .dijkstra(weight: .value))
        let routes = visits.settledPaths()
        #expect(routes.path(to: 4)?.vertices == [3, 2, 1, 4])
        #expect(routes.path(to: 0)?.vertices == [0])
        #expect(visits.map(\.currentVertex).count == 5)
        #expect(graph.shortestDistances(fromAnyOf: [0, 3], using: .dijkstra(weight: .value).withinCost(1)) == [0: 0, 3: 0, 2: 1, 1: 1])
        #expect(graph.shortestDistances(fromAnyOf: [0, 3], using: .dijkstra(weight: .value).stoppingAfterExpanding(2)) == [0: 0, 3: 0])
    }
#endif
