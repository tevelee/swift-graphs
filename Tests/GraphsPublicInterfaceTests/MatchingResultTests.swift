import Graphs
import Testing

struct MatchingResultTests {
    @Test func oneLegacyPairHasAnUnambiguousPartner() {
        let single = MatchingResult(
            matchingSize: 1,
            matchingEdges: ["road"],
            matchedVertices: [0, 1],
            unmatchedVertices: [],
            matchedLeftVertices: [0],
            matchedRightVertices: [1],
            unmatchedLeftVertices: [],
            unmatchedRightVertices: []
        )
        #expect(single.partner(of: 0) == 1)
        #expect(single.partner(of: 1) == 0)
    }

    @Test func matchingEdgesDeterminePartnersInBothDirections() throws {
        var graph = KeyedGraph<String, Void, Int>()
        for key in ["A", "B", "C", "D", "E"] { graph[key] = () }
        let forwardEdge = graph.addEdge(from: "A", to: "B", value: 1)
        let forward = try #require(forwardEdge)
        let reverseEdge = graph.addEdge(from: "D", to: "C", value: 1)
        let reverse = try #require(reverseEdge)
        let view = try #require(BipartiteGraphView(graph))
        let result = try #require(MatchingResult(matchingEdges: [forward, reverse], in: view))
        #expect(result.matchingSize == 2)
        #expect(result.matchingEdges == [forward, reverse])
        #expect(result.partner(of: "A") == "B" && result.partner(of: "B") == "A")
        #expect(result.partner(of: "C") == "D" && result.partner(of: "D") == "C")
        #expect(result.unmatchedVertices == ["E"])
        #expect(MatchingResult(matchingEdges: [forward, forward], in: view) == nil)
        let empty = try #require(MatchingResult(matchingEdges: [], in: view))
        #expect(empty.matchedVertices.isEmpty)
        #expect(empty.unmatchedVertices.count == 5)
    }
}
