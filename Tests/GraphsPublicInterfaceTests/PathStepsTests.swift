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

@Test func buildsPathsFromOrderedEdges() throws {
    var roads = WeightedGraph<Int, Int>()
    let first = roads.addEdge(from: 0, to: 1, value: 1)
    let second = roads.addEdge(from: 0, to: 1, value: 2)
    let loop = roads.addEdge(from: 1, to: 1, value: 3)
    let back = roads.addEdge(from: 1, to: 0, value: 4)
    let steps = [second, loop, back, first]
    let path = try #require(GraphPath(from: 0, edges: AnyIterator(steps.makeIterator()), in: roads))
    #expect(path.vertices == [0, 1, 1, 0, 1])
    #expect(path.edges == steps)
    #expect(path.destination == 1)
    #expect(GraphPath(from: 0, edges: [], in: roads)?.vertices == [0])
    #expect(GraphPath(from: 0, edges: [back], in: roads) == nil)
    #expect(GraphPath(from: 0, edges: [first, second], in: roads) == nil)
    roads.remove(edge: first)
    #expect(GraphPath(from: 0, edges: [first], in: roads) == nil)
}
