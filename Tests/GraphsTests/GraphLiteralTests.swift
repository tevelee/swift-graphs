import Testing

@testable import Graphs

struct GraphLiteralTests {
    @Test func inlineGraphListsTheSuccessorsOfEachVertex() {
        let modules: InlineGraph = ["App": ["UI", "Core"], "UI": ["Core"], "Mock": []]

        #expect(Array(modules.vertices()) == ["App", "UI", "Mock", "Core"])
        #expect(
            modules.edges() == [
                SimpleEdge(source: "App", destination: "UI"),
                SimpleEdge(source: "App", destination: "Core"),
                SimpleEdge(source: "UI", destination: "Core"),
            ]
        )
    }

    @Test func weightedGraphListsTheWeightOfEachSuccessor() {
        let roads: WeightedGraph = ["SF": ["LA": 380, "Vegas": 570], "LA": ["Vegas": 270], "Island": [:]]

        #expect(Array(roads.vertices()) == ["SF", "LA", "Island", "Vegas"])
        #expect(roads.edges().map { "\($0.source)-\($0.destination) \(roads[$0])" } == ["SF-LA 380", "SF-Vegas 570", "LA-Vegas 270"])
    }

    @Test func emptyLiteralsMakeEmptyGraphs() {
        let modules: InlineGraph<String, SimpleEdge<String>> = [:]
        let roads: WeightedGraph<String, UInt> = [:]

        #expect(modules.vertexCount == 0)
        #expect(roads.vertexCount == 0)
    }

    @Test func repeatedKeysAndSuccessorsAddParallelEdges() {
        let trains = InlineGraph(dictionaryLiteral: ("A", ["B", "B"]), ("A", ["C"]))
        let flights = WeightedGraph(dictionaryLiteral: ("A", KeyValuePairs(dictionaryLiteral: ("B", 1), ("B", 2))), ("A", ["C": 3]))

        #expect(trains.edges().map(\.destination) == ["B", "B", "C"])
        #expect(flights.edges().map { flights[$0] } == [1, 2, 3])
        #expect(Array(flights.vertices()) == ["A", "B", "C"])
    }
}
