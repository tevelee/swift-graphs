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

@Test func aPolicyCanReadTheTreeOfAnotherRoot() {
    typealias G = InlineGraph<Int, SimpleEdge<Int>>
    let graph = G(edges: [(0, 1), (2, 3), (3, 4)])
    var retained: BreadthFirstSearch<G>.Result?
    let strategy = BFSSearch<G>().allowingTraversal { step in
        guard step.from == 2 else { return true }
        retained = step.context
        return step.context.vertices(to: 1, in: graph) == [0, 1]
    }
    #expect(graph.search(fromAnyOf: [0, 2], using: strategy).map(\.currentVertex) == [0, 2, 1, 3, 4])
    #expect(retained?.vertices(to: 0, in: graph) == [0])
    #expect(retained?.vertices(to: 1, in: graph) == [0, 1])
    #expect(retained?.vertices(in: graph) == [2])
    #expect(retained?.hasPath(to: 3) == false)
}

@Test func snapshotPoliciesMayContinueThroughAnotherRootsWinningVertex() {
    let graph = InlineGraph(edges: [(0, 2), (1, 2), (2, 3), (3, 4), (4, 2)])
    let strategy = BFSSearch<InlineGraph<Int, SimpleEdge<Int>>>().allowingTraversal {
        $0.to != 3 || $0.context.origin == 1
    }
    for roots in [[0, 1], [1, 0], [0, 0, 1]] {
        let visits = graph.search(fromAnyOf: roots, using: strategy)
        #expect(visits.map(\.currentVertex) == [roots[0], 1 - roots[0], 2, 3, 4])
        let paths = visits.settledPaths()
        #expect(paths.path(to: 4)?.vertices == [1, 2, 3, 4])
        #expect(paths.path(to: 2)?.vertices == [roots[0], 2])
        #expect(paths.path(to: 3)?.vertices == [1, 2, 3])
        #expect(graph.shortestDistances(fromAnyOf: roots, using: strategy)[3] == 2)
    }
    #expect(graph.shortestDistances(fromAnyOf: [0, 1], using: strategy.stoppingAfterExpanding(4))[3] == nil)
    #expect(graph.shortestDistances(fromAnyOf: [0, 1], using: strategy.stoppingAfterDiscovering(4))[3] == nil)
}
