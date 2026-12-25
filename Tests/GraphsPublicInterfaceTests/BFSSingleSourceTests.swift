import Graphs
import Testing

@Test func savesABreadthFirstTree() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3)])
    let strategy = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().allowingTraversal { from, to in from != 0 || to != 2 }
    let paths = graph.shortestPaths(from: 0, using: strategy)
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

@Test func oneBFSStrategySupportsTraversalAndSavedPaths() {
    let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 2), (2, 3)])
    let bfs = BreadthFirstSearch<InlineGraph<Int, SimpleEdge<Int>>>().excluding([1]).withinHops(1)
    var examined: [Int] = []
    let observed = bfs.observing(.vertexExamined) { examined.append($0) }
    let traversal = graph.traverse(from: 0, using: observed)
    #expect(traversal.vertices == [0, 2])
    #expect(traversal.edges.map(\.destination) == [1, 2, 3])
    #expect(examined == [0, 2])
    let paths = graph.shortestPaths(from: 0, using: observed)
    #expect(paths.distance(to: 1) == .infinite)
    #expect(paths.path(to: 2, in: graph)?.vertices == [0, 2])
    #expect(examined == [0, 2, 0, 2])
    #expect(graph.shortestPaths(from: 0, using: .bfs().withinHops(1)).distance(to: 3) == .infinite)
    #expect(graph.shortestPathsForAllPairs(using: bfs.allPairs()).distance(from: 2, to: 3) == .finite(1))
    #expect(graph.traverse(from: 0, using: bfs.stoppingAfterExpanding(1)).vertices == [0])
    #expect(graph.shortestPaths(from: 0, using: bfs.stoppingAfterExpanding(1)).distance(to: 2) == .infinite)
}
