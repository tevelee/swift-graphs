import Graphs
import Testing

@Test func rootingUsesDirectedReachability() {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    #expect(graph.isConnected(using: .bfs()))
    #expect(graph.isConnected(using: .dfs().startingAt(0)))
    #expect(!graph.isConnected(using: .bfs().startingAt(2)))
}

@Test func orbitCanCompareByEquivalenceClass() {
    let orbit = Orbit(from: 0, using: .floyd().comparing { $0 % 3 == $1 % 3 }) { $0 + 1 }
    #expect(orbit.vertices == [0, 1, 2] && orbit.period == 3)
}
