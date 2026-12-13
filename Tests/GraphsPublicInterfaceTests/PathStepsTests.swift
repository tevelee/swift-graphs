import Graphs
import Testing

@Test func followsPathInTraversalOrder() throws {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    let path = try #require(graph.shortestPath(from: 0, to: 2))
    #expect(path.steps.map(\.source) == [0, 1])
    #expect(path.steps.map(\.destination) == [1, 2])
    #expect(path.steps.map(\.edge) == path.edges)
    let costs = DictionaryPropertyMap<SimpleEdge<Int>, Int>(defaultValue: 3)
    #expect(path.total(using: costs) == 6)
    #expect(graph.shortestPath(from: 1, to: 1)?.total(using: costs) == 0)
}
