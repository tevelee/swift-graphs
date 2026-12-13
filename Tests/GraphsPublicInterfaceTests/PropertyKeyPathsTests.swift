import Graphs
import Testing

private enum TravelTime: EdgeProperty { static let defaultValue: UInt = 1 }
private enum StopCode: VertexProperty { static let defaultValue = "" }
extension VertexPropertyValues {
    fileprivate var stopCode: String { self[StopCode.self] }
}
extension EdgePropertyValues {
    fileprivate var travelTime: UInt { self[TravelTime.self] }
}
@Test func readsPropertiesUsingKeyPaths() throws {
    var graph = AdjacencyList()
    let a = graph.addVertex { $0[StopCode.self] = "A" }
    let b = graph.addVertex()
    let added = graph.addEdge(from: a, to: b) { $0[TravelTime.self] = 4 }
    let edge = try #require(added)
    let times = graph.edgeMap(of: \.travelTime)
    let names = graph.vertexMap(of: \.stopCode)
    graph[edge][TravelTime.self] = 7
    #expect(times[edge] == 4 && names[a] == "A" && names[b].isEmpty)
}
