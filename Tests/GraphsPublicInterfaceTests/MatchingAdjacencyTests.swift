import Graphs
import Testing

struct MatchingAdjacencyTests {
    private func neighbors<G: AdjacencyGraph>(_ graph: G, of vertex: G.VertexDescriptor) -> [G.VertexDescriptor] {
        Array(graph.adjacentVertices(of: vertex))
    }

    @Test func generalMatchingListsAnOptionalPartnerWithoutComparingEdges() {
        struct Link {}
        let matching = GeneralMatchingResult<Int?, Link>(vertices: [nil, 1, 2], pairs: [(nil, 1, Link())])
        #expect(neighbors(matching, of: 1) == [nil])
        #expect(neighbors(matching, of: nil) == [1])
        #expect(neighbors(matching, of: 2).isEmpty)
        #expect(neighbors(matching, of: 3).isEmpty)
    }

    @Test func bipartiteMatchingListsOnlySelectedNeighborsInBothDirections() throws {
        let input = InlineGraph(vertices: 0 ... 3, edges: [(0, 2), (3, 0), (1, 3)])
        let jobs = try #require(input.bipartiteView { $0 < 2 ? .left : .right })
        let chosen = SimpleEdge(source: 3, destination: 0)
        let matching = try #require(MatchingResult(matchingEdges: [chosen], in: jobs))
        #expect(neighbors(matching, of: 0) == [3])
        #expect(neighbors(matching, of: 3) == [0])
        #expect(neighbors(matching, of: 1).isEmpty)
        #expect(neighbors(matching, of: 2).isEmpty)
        for vertex in matching.vertices() {
            #expect(neighbors(matching, of: vertex) == matching.outgoingEdges(of: vertex).map(\.destination))
        }
    }
}
