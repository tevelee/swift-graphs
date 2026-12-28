import Graphs
import Testing

struct PropertyKeyReaderTests {
    private enum Name: VertexProperty { static let defaultValue = "Unknown" }
    private enum Minutes: EdgeProperty { static let defaultValue: UInt = 1 }
    private enum Fare: EdgeProperty { static let defaultValue = 2 }

    @Test func keyMapsCaptureValuesWhileACostReadsTheGraphAtUse() throws {
        var graph = AdjacencyList()
        let a = graph.addVertex { $0[Name.self] = "Home" }
        let b = graph.addVertex()
        let insertion = graph.addEdge(from: a, to: b)
        let edge = try #require(insertion)
        let names = graph.vertexMap(of: Name.self)
        let minutes = graph.edgeMap(of: Minutes.self)
        let cost: CostDefinition<AdjacencyList, UInt> = .property(Minutes.self)

        graph[b][Name.self] = "Station"
        graph[edge][Minutes.self] = 8
        #expect([a, b].map(names) == ["Home", "Unknown"])
        #expect(graph.vertexMap(of: Name.self)[b] == "Station")
        #expect(minutes[edge] == 1)
        #expect(graph.costs(cost)[edge] == 8)
        #expect(graph.costs(.nonnegative(.property(Fare.self)))[edge] == Nonnegative(2))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func strategiesInferPropertyValuesWithoutAKeyPath() {
            var graph = AdjacencyList()
            let a = graph.addVertex()
            let b = graph.addVertex()
            let c = graph.addVertex()
            graph.addEdge(from: a, to: c) { $0[Minutes.self] = 9 }
            graph.addEdge(from: a, to: b)
            graph.addEdge(from: b, to: c)
            let path = graph.shortestPath(from: a, to: c, weight: .property(Minutes.self))
            #expect(path?.vertices == [a, b, c])
            #expect(path?.total(using: graph.edgeMap(of: Fare.self)) == 4)
            #expect(graph.shortestDistance(from: a, to: c, weight: .nonnegative(.property(Fare.self))) == 2)
        }
    #endif
}
