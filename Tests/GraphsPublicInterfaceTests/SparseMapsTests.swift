import Graphs
import Testing

@Test func infersSparseDefaults() {
    let g = InlineGraph(edges: [(1, 2)])
    var visited = g.makeVertexMap(default: false)
    visited[1] = true
    let prices = g.makeEdgeMap(default: 2)
    #expect(visited[1] && !visited[2])
    #expect(prices[SimpleEdge(source: 1, destination: 2)] == 2)
    let hops = g.shortestDistances(from: 1, storingIn: .sparse(), using: .bfs())
    let other = g.shortestDistances(from: 1, storingIn: .sparse(default: nil), using: .bfs())
    #expect(hops[2] == 1 && other[2] == 1 && hops[3] == nil)
}
