import Graphs
import Testing

struct CentralityMapTests {
    @Test func aScoreMapReadsRawValuesWithTheSameFallbackAsTheResult() {
        func read(_ scores: some PropertyMap<String, Double>) -> [Double] {
            ["A", "B", "unknown"].map { scores[$0] }
        }
        let result = CentralityResult(values: ["A": 4.0, "B": 2.0])
        #expect(read(result) == [4, 2, 0])
        #expect(result["B"] == result.centrality(for: "B"))
        #expect(result.normalizedCentrality(for: "B") == 0)
        #expect(result.values["unknown"] == nil)
        #expect(read(CentralityResult<String>.incomplete) == [0, 0, 0])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @Test func degreeScoresAndMinMaxScalingUseDifferentBaselines() {
            let graph = InlineGraph(edges: [(0, 1), (0, 1), (1, 2), (2, 3), (3, 0)])
            let result = graph.centrality()
            #expect(graph.centrality(using: .degree().unnormalized()).values == [0: 2, 1: 1, 2: 1, 3: 1])
            #expect(result.values == [0: 1, 1: 0.5, 2: 0.5, 3: 0.5])
            #expect(result.normalizedValues == [0: 1, 1: 0, 2: 0, 3: 0])
        }

        @Test func savedDegreeScoresPersonalizePageRank() throws {
            let links = InlineGraph(edges: [("A", "B"), ("A", "C"), ("B", "C")])
            let degree = links.centrality(using: .degree().unnormalized())
            let expected = DictionaryPropertyMap(["A": 2.0, "B": 1.0], defaultValue: 0.0)
            let reference = try links.centrality(using: .pageRank(personalization: expected))
            let rank = try links.centrality(using: .pageRank().personalized(by: degree))
            #expect(rank.values == reference.values)
            #expect(degree["A"] == 2 && degree["B"] == 1 && degree["C"] == 0)
            #expect(throws: PageRankError.invalidPersonalization) {
                try links.centrality(using: .pageRank(personalization: CentralityResult<String>.incomplete))
            }
        }
    #endif
}
