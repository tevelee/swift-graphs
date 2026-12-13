import Graphs
import Testing

@Test func savesABreadthFirstTree() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3)])
    let strategy = BFSSearch<InlineGraph<Int, SimpleEdge<Int>>>().allowingTraversal { from, to in from != 0 || to != 2 }
    let paths = graph.shortestPaths(from: 0, using: strategy.singleSource())
    #expect(paths.path(to: 3, in: graph)?.vertices == [0, 1, 2, 3])
    #expect(paths.distance(to: 3) == .finite(3))
}

@Test func infersBreadthFirstPathsFromTheGraph() {
    let graph = InlineGraph(edges: [("A", "B"), ("B", "C"), ("D", "C")])
    let paths = graph.shortestPaths(from: "A", using: .bfs())
    #expect(paths.distance(to: "C") == .finite(2))
    #expect(paths.path(to: "C", in: graph)?.vertices == ["A", "B", "C"])
    #expect(paths.distance(to: "D") == .infinite)
    #expect(graph.shortestDistances(from: "A", using: .bfs()) == ["A": 0, "B": 1, "C": 2])
}
