import Graphs
import Testing

@Test func infersWeightedRows() {
    let graph = WeightedGraph<String, UInt>(vertices: ["D"]) {
        ("A", "B", 4)
        ("A", "B", 3)
        ("B", "C", 5)
    }
    #expect(Array(graph.vertices()) == ["D", "A", "B", "C"])
    #expect(graph.edges(from: "A", to: "B").map { graph[$0] } == [4, 3])
    let inferred = KeyedGraph { (1, 2, "line") }
    #expect(inferred.edgeCount == 1)
}
