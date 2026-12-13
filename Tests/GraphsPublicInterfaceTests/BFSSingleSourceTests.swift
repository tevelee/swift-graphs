import Graphs
import Testing

@Test func savesABreadthFirstTree() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3)])
    let strategy = BFSSearch<InlineGraph<Int, SimpleEdge<Int>>>().allowingTraversal { from, to in from != 0 || to != 2 }
    let paths = graph.shortestPaths(from: 0, using: strategy.singleSource())
    #expect(paths.path(to: 3, in: graph)?.vertices == [0, 1, 2, 3])
    #expect(paths.distance(to: 3) == .finite(3))
}
