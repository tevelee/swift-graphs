import Graphs
import Testing

@Test func usesStoredEdgeValueAsCost() {
    var g = KeyedGraph<Int, Void, UInt>()
    g[1] = ()
    g[2] = ()
    let e = g.addEdge(from: 1, to: 2, value: 3)
    let price = CostDefinition<KeyedGraph<Int, Void, UInt>, UInt>.value
    #expect(price.costToExplore(e, g) == 3)
    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        let costs = g.shortestDistances(from: 1, using: .dijkstra(weight: .value))
        #expect(costs[2] == 3)
    #endif
}
