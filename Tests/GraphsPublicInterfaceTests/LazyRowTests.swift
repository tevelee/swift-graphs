import Graphs
import Testing

@Test func rowsStartOneSearchPerRequest() throws {
    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    var seen: [Int] = []
    let bfs = BFSSearch<InlineGraph<Int, SimpleEdge<Int>>>().observing(.vertexExamined) { seen.append($0) }
    let rows = graph.distanceRows(using: bfs)
    var it = rows.makeIterator()
    #expect(seen.isEmpty)
    let value = it.next()
    let first = try #require(value)
    #expect(first.source == 0 && first.distances[2] == 2)
    #expect(seen == [0, 1, 2])
    #expect(it.next()?.distances[2] == 1)
    #expect(first.distances[2] == 2)
    #expect(seen == [0, 1, 2, 1, 2])
    let paths = graph.shortestPathRows(using: bfs)
    #expect(paths.map(\.source) == [0, 1, 2])
    #expect(paths.first(where: { _ in true })?.path(to: 2, in: graph)?.vertices == [0, 1, 2])
}
