import Graphs
import Testing

@Test func infersSparseDefaults() {
    let g = InlineGraph(edges: [(1, 2)])
    var visited = g.makeVertexMap(default: false)
    visited[1] = true
    let prices = g.makeEdgeMap(default: 2)
    #expect(visited[1] && !visited[2])
    #expect(prices[SimpleEdge(source: 1, destination: 2)] == 2)
    let hops = g.shortestDistances(from: 1, storingIn: .sparse(), using: .bfs())
    let other = g.shortestDistances(from: 1, storingIn: .sparse(default: nil), using: .bfs())
    #expect(hops[2] == 1 && other[2] == 1 && hops[3] == nil)
}

@Test func editsStayLocalToTheSelectedVertexOrEdge() {
    enum Stops: VertexProperty { static let defaultValue: [String] = [] }
    enum Minutes: EdgeProperty { static let defaultValue = 5 }

    let graph = InlineGraph(edges: [(0, 1), (1, 2)])
    let first = SimpleEdge(source: 0, destination: 1)
    let second = SimpleEdge(source: 1, destination: 2)
    var stations = graph.makeVertexMap(default: VertexPropertyValues())
    var travel = graph.makeEdgeMap(default: EdgePropertyValues())
    stations[1][Stops.self].append("Museum")
    travel[first][Minutes.self] = 3

    let savedStations = stations
    let savedTravel = travel
    stations[1][Stops.self].append("Park")
    travel[first][Minutes.self] += 1
    #expect(stations[1][Stops.self] == ["Museum", "Park"])
    #expect(savedStations[1][Stops.self] == ["Museum"])
    #expect(stations[0][Stops.self].isEmpty)
    #expect(travel[first][Minutes.self] == 4)
    #expect(savedTravel[first][Minutes.self] == 3)
    #expect(travel[second][Minutes.self] == 5)
}
