import Foundation
import Graphs
import Testing

/// A weighted graph has nothing to store on its vertices, which must not stop it from being saved.
struct WeightedGraphCodingTests {
    private struct Trip: Codable {
        var title: String
        var routes: WeightedGraph<String, Double>
    }

    private func contents<VertexValue, EdgeValue>(of graph: KeyedGraph<String, VertexValue, EdgeValue>) -> [String] {
        Array(graph.vertices()) + graph.edges().map { "\($0.source) > \($0.destination): \(graph[$0])" }
    }

    @Test func weightedGraphsAreCodable() throws {
        let routes = WeightedGraph<String, Double>(vertices: ["Island"]) {
            ("SF", "LA", 380.5)
            ("LA", "SF", 390)
            ("SF", "LA", 410)
        }
        let data = try JSONEncoder().encode(Trip(title: "Coast", routes: routes))
        let trip = try JSONDecoder().decode(Trip.self, from: data)
        #expect(trip.title == "Coast")
        #expect(contents(of: trip.routes) == contents(of: routes))
    }

    @Test func verticesWithoutValuesAreSavedAsTheirKey() throws {
        let routes = WeightedGraph<String, Int> { ("A", "B", 3) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let json = String(data: try encoder.encode(routes), encoding: .utf8)
        #expect(json == #"{"edges":[{"destination":"B","source":"A","value":3}],"vertices":[{"key":"A"},{"key":"B"}]}"#)
    }

    @Test func optionalVertexValuesKeepTheirNull() throws {
        var stock = KeyedGraph<String, Int?, Int>()
        stock["A"] = .some(nil)
        stock["B"] = 4
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(stock)
        #expect(String(data: data, encoding: .utf8) == #"{"edges":[],"vertices":[{"key":"A","value":null},{"key":"B","value":4}]}"#)
        let restored = try JSONDecoder().decode(KeyedGraph<String, Int?, Int>.self, from: data)
        #expect(restored["A"] == .some(.none))
        #expect(restored["B"] == 4)
    }

    @Test func genericEqualityAndCoding() throws {
        func roundTrip<T: Equatable & Codable>(_ graph: T) throws {
            let copy = try JSONDecoder().decode(T.self, from: JSONEncoder().encode(graph))
            #expect(copy == graph)
        }
        var records = KeyedGraph<String, Int, Int>()
        records["A"] = 1
        try roundTrip(records)
        var optional = KeyedGraph<String, NoValue?, Int>()
        optional["A"] = .some(nil)
        #expect(optional.addEdge(from: "A", to: "B", value: 1) == nil)
        try roundTrip(optional)
        var links = KeyedGraph<String, NoValue, NoValue>()
        links.addVertex("Island")
        links.addEdge(from: "A", to: "B")
        links.addVertex("A")
        try roundTrip(links)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let json = String(data: try encoder.encode(links), encoding: .utf8)
        #expect(json == #"{"edges":[{"destination":"B","source":"A"}],"vertices":[{"key":"Island"},{"key":"A"},{"key":"B"}]}"#)
    }
}
