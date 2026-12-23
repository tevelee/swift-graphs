import Testing

@testable import Graphs

struct GraphCopyTests {
    let roads = WeightedGraph<String, UInt>(vertices: ["Island"]) {
        ("SF", "LA", 380)
        ("SF", "LA", 400)
        ("LA", "SD", 120)
        ("SF", "SD", 500)
    }

    private func text(_ graph: WeightedGraph<String, UInt>) -> [String] {
        graph.edges().map { "\($0.source)-\($0.destination) \(graph[$0])" }
    }

    @Test func aFilteredWeightedGraphBecomesEditable() {
        var copy = WeightedGraph(roads.filterVertices { $0 != "SD" })
        copy.addEdge(from: "LA", to: "Vegas", value: 270)

        #expect(Array(copy.vertices()) == ["Island", "SF", "LA", "Vegas"])
        #expect(text(copy) == ["SF-LA 380", "SF-LA 400", "LA-Vegas 270"])
        #expect(roads.edgeCount == 4)
    }

    @Test func aReversedGraphKeepsItsDirections() {
        let copy = WeightedGraph(roads.reversed())

        #expect(text(copy) == ["LA-SF 380", "LA-SF 400", "SD-LA 120", "SD-SF 500"])
        #expect(InlineGraph(roads.reversed()).edges().map { "\($0.source)-\($0.destination)" } == ["LA-SF", "LA-SF", "SD-LA", "SD-SF"])
    }

    @Test func anUndirectedGraphGetsAnEdgeForEachDirection() {
        let trail = WeightedGraph<String, UInt>(edges: [("A", "B", 3)])

        #expect(text(WeightedGraph(trail.undirected())) == ["A-B 3", "B-A 3"])
    }

    @Test func aWeightCanBeComputedForAnyGraph() {
        let trains = InlineGraph(vertices: ["Depot"], edges: [("London", "Paris"), ("Paris", "Rome")])
        let hops = WeightedGraph(trains, weight: .unit)
        let hours = WeightedGraph(roads, weight: .value { Double($0) / 100 })

        #expect(text(hops) == ["London-Paris 1", "Paris-Rome 1"])
        #expect(Array(hops.vertices()) == ["Depot", "London", "Paris", "Rome"])
        #expect(hours[from: "SF", to: "LA"] == 3.8)
    }

    @Test func anInlineGraphCopiesTheStructure() {
        var copy = InlineGraph(roads.filterEdges { roads[$0] < 450 })
        copy.remove(vertex: "SD")

        #expect(Array(copy.vertices()) == ["Island", "SF", "LA"])
        #expect(copy.edges() == [SimpleEdge(source: "SF", destination: "LA"), SimpleEdge(source: "SF", destination: "LA")])
    }
}
