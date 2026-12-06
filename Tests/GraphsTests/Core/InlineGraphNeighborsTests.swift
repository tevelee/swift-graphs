import Graphs
import Testing

struct InlineGraphNeighborsTests {
    @Test func keepsVertexAndNeighborOrderIncludingDestinationOnlyVertices() {
        var queried: [String] = []
        let graph = InlineGraph(vertices: ["a", "isolated", "b", "a"]) { vertex -> [String] in
            queried.append(vertex)
            return vertex == "a" ? ["c", "b", "a", "c"] : []
        }
        #expect(queried == ["a", "isolated", "b"])
        #expect(Array(graph.vertices()) == ["a", "isolated", "b", "c"])
        #expect(Array(graph.successors(of: "a")) == ["c", "b", "a", "c"])
        #expect(graph.outDegree(of: "isolated") == 0)
        #expect(graph.outDegree(of: "c") == 0)
        #expect(graph.edgeCount == 4)
    }

    @Test func emptyVertexListDoesNotCallNeighbors() {
        let graph = InlineGraph(vertices: [Int]()) { vertex in
            Issue.record("Unexpected vertex \(vertex)")
            return [vertex]
        }
        #expect(graph.vertexCount == 0)
    }
}
