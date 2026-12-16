import Graphs
import Testing

struct MatchingResultTests {
    @Test func matchingEdgesDeterminePartnersInBothDirections() throws {
        var graph = KeyedGraph<String, Void, Int>()
        for key in ["A", "B", "C", "D", "E"] { graph[key] = () }
        let forwardEdge = graph.addEdge(from: "A", to: "B", value: 1)
        let forward = try #require(forwardEdge)
        let reverseEdge = graph.addEdge(from: "D", to: "C", value: 1)
        let reverse = try #require(reverseEdge)
        let view = try #require(BipartiteGraphView(graph))
        let single = try #require(MatchingResult(matchingEdges: [forward], in: view))
        #expect(single.partner(of: "A") == "B" && single.partner(of: "B") == "A")
        let result = try #require(MatchingResult(matchingEdges: [forward, reverse], in: view))
        #expect(result.matchingSize == 2)
        #expect(result.treeCount == 3 && result.vertexCount == 5)
        #expect(result.vertices() == ["A", "B", "C", "D", "E"])
        #expect(result.edges().map(\.base) == [forward, reverse])
        #expect(result.outDegree(of: "E") == 0)
        #expect(result.distanceSums() == ["A": 1, "B": 1, "C": 1, "D": 1, "E": 0])
        let cd = try #require(result.edge(from: "C", to: "D"))
        let dc = try #require(result.edge(from: "D", to: "C"))
        #expect(cd.base == reverse && dc.base == reverse)
        #expect(result.edgeIdentity(of: cd) == result.edgeIdentity(of: dc))
        #expect(result.incomingEdges(of: "D") == [cd])
        #expect(result.path(from: "A", to: "D") == nil)
        #expect(result.matchingEdges == [forward, reverse])
        #expect(result.partner(of: "A") == "B" && result.partner(of: "B") == "A")
        #expect(result.partner(of: "C") == "D" && result.partner(of: "D") == "C")
        #expect(result.unmatchedVertices == ["E"])
        #expect(MatchingResult(matchingEdges: [forward, forward], in: view) == nil)
        let empty = try #require(MatchingResult(matchingEdges: [], in: view))
        #expect(empty.treeCount == 5)
        #expect(empty.matchedVertices.isEmpty)
        #expect(empty.unmatchedVertices.count == 5)
    }
}
