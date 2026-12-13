import GraphFields
import Graphs
import Testing

extension VertexPropertyValues {
    @VertexField var station: String = "Unknown"
}
extension EdgePropertyValues {
    @EdgeField var minutes: UInt = 1
    @EdgeField var fare: UInt = 2
}

@Test func separateFields() throws {
    var graph = AdjacencyList()
    let a = graph.addVertex { $0.station = "A" }
    let b = graph.addVertex()
    let added = graph.addEdge(from: a, to: b) { $0.minutes = 7 }
    let edge = try #require(added)
    #expect(graph[a].station == "A" && graph[b].station == "Unknown")
    #expect(graph[edge].minutes == 7 && graph[edge].fare == 2)
    let costs = graph.shortestDistances(from: a, using: .dijkstra(weight: .property(\.minutes)))
    #expect(costs[b] == 7)
}
