import Foundation
import Graphs

/// A stored graph makes its owner codable only while the graph's own conformance holds.
private struct Network<Station: Codable>: Codable {
    var tracks: KeyedGraph<String, Station, Int>
}

func savedGraphs() throws {
    func restored<Key: Codable & Hashable, Vertex: Codable, Edge: Codable>(
        _ graph: KeyedGraph<Key, Vertex, Edge>
    ) throws -> KeyedGraph<Key, Vertex, Edge> {
        try JSONDecoder().decode(KeyedGraph<Key, Vertex, Edge>.self, from: JSONEncoder().encode(graph))
    }

    let weighted = WeightedGraph<String, Int>(vertices: ["Island"]) {
        ("Center", "Airport", 18)
    }
    precondition(weighted.contains(vertex: "Island"))
    precondition(weighted.edges().map { weighted[$0] } == [18])

    var tracks = KeyedGraph<String, [Int], Int>()
    tracks["Center"] = [1, 2]
    tracks["Airport"] = [3]
    tracks.addEdge(from: "Center", to: "Airport", value: 18)

    let copy = try restored(tracks)
    let network = try JSONDecoder().decode(Network<[Int]>.self, from: JSONEncoder().encode(Network(tracks: tracks)))
    for graph in [copy, network.tracks] {
        precondition(graph["Center"] == [1, 2] && graph["Airport"] == [3])
        precondition(graph.edges().map { graph[$0] } == [18])
    }
    print("Verified \(#function)")
}
