import Foundation
import Graphs
import Testing

/// A graph built from the caller's own values can be saved and loaded.
struct InlineGraphCodingTests {
    private struct Train: EdgeProtocol, Codable, Equatable {
        let source, destination: String
        let minutes: UInt
    }

    @Test func restoresVerticesEdgesAndTheirOrder() throws {
        var graph = InlineGraph(edges: [("B", "A"), ("B", "C"), ("A", "C"), ("B", "A")])
        graph.addVertex("Island")
        let copy = try JSONDecoder().decode(InlineGraph<String, SimpleEdge<String>>.self, from: JSONEncoder().encode(graph))
        #expect(copy.vertices() == graph.vertices())
        #expect(copy.edges() == graph.edges())
    }

    @Test func keepsTheFieldsOfACustomEdge() throws {
        let trips = InlineGraph(edges: [
            Train(source: "Center", destination: "Airport", minutes: 45), Train(source: "Harbor", destination: "Airport", minutes: 25),
        ])
        let copy = try JSONDecoder().decode(InlineGraph<String, Train>.self, from: JSONEncoder().encode(trips))
        #expect(copy.edges() == trips.edges())
    }

    @Test func writesAReadableDocument() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let saved = try encoder.encode(InlineGraph(edges: [("A", "B")]))
        #expect(saved == Data(#"{"edges":[{"destination":"B","source":"A"}],"vertices":["A","B"]}"#.utf8))
    }

    @Test(
        arguments: [
            #"{"vertices":["A"],"edges":[{"source":"A","destination":"B"}]}"#,
            #"{"vertices":["B"],"edges":[{"source":"A","destination":"B"}]}"#,
            #"{"vertices":["A","A"],"edges":[]}"#,
        ])
    func rejectsABrokenDocument(_ text: String) {
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(InlineGraph<String, SimpleEdge<String>>.self, from: Data(text.utf8)) }
    }
}
