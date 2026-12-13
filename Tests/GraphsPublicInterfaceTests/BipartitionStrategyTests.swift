import Graphs
import Testing

@Test func partitionAndValidationShareTheObservedColoring() throws {
    let graph = InlineGraph(edges: [(0, 1), (2, 1), (2, 1), (4, 3)])
    var examined: [Int] = []
    let bfs = try #require(graph.bipartition(using: .bfs().observing(.vertexExamined) { examined.append($0) }))
    let plain = try #require(graph.bipartition())
    #expect(bfs.left == plain.left)
    #expect(bfs.right == plain.right)
    #expect(Set(examined) == Set(graph.vertices()))
    #expect(examined.count == 5)
    let dfs = try #require(graph.bipartition(using: .dfs()))
    #expect(Set(bfs.left) == Set(dfs.left))
    #expect(Set(bfs.right) == Set(dfs.right))
    let triangle = InlineGraph(edges: [(0, 1), (2, 1), (2, 0)])
    #expect(triangle.bipartition(using: .dfs()) == nil)
    #expect(triangle.bipartition(using: .bfs()) == nil)
    #expect(!triangle.isBipartite(using: .bfs()))
}
