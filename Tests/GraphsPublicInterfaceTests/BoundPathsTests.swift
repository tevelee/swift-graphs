import Graphs
import Testing

@Test func rootedPathsUseTheirOriginalDescriptors() throws {
    let g = InlineGraph(edges: [(0, 1), (1, 2), (3, 3)])
    let first = SimpleEdge(source: 0, destination: 1)
    let second = SimpleEdge(source: 1, destination: 2)
    let paths = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(
        source: 0,
        distances: [0: .finite(0), 1: .finite(2), 2: .finite(3), 3: .infinite],
        predecessors: [1: first, 2: second],
        hasNegativeCycle: false
    )
    let bound = BoundPaths(graph: g, paths: paths)
    #expect(bound.path(to: 2)?.edges == [first, second] && bound.path(to: 3) == nil)
    #expect(bound.source == 0)
    #expect(bound.distance(to: 2) == .finite(3))
    let tree = try #require(bound.tree())
    #expect(tree.vertexCount == 3 && tree.edgeCount == 2)
    #expect(tree.root == 0 && tree.depth(of: 2) == 2)
    #expect(tree.path(to: 2)?.edges == [first, second])
    let copy = try #require(bound.makePredecessorGraph())
    #expect(copy.edges().map { copy[$0] } == [first, second])
    #expect(copy[2] == 3)
    let invalid = SingleSourceShortestPaths<Int, SimpleEdge<Int>, Int>(source: 0, distances: [0: .finite(0)], predecessors: [:], hasNegativeCycle: true)
    #expect(BoundPaths(graph: g, paths: invalid).source == 0)
    #expect(BoundPaths(graph: g, paths: invalid).tree() == nil)
}
