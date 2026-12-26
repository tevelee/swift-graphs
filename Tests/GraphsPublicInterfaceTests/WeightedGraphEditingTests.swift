import Foundation
import Graphs
import Testing

/// A weighted graph stores nothing on its vertices, so an edge is enough to add them.
struct WeightedGraphEditingTests {
    @Test func addingAnEdgeAddsMissingEndpoints() {
        var roads = WeightedGraph<String, UInt>()
        roads.addVertex("B")
        let first: KeyedEdge<String> = roads.addEdge(from: "A", to: "B", value: 4)
        roads.addEdge(from: "B", to: "C", value: 2)
        #expect(Array(roads.vertices()) == ["B", "A", "C"])
        #expect(roads[first] == 4)
        #expect(roads.outgoingEdges(of: "A") == [first])
        #expect(roads.incomingEdges(of: "C").map(\.source) == ["B"])
    }

    @Test func everySpellingAddsTheEdge() throws {
        // An optional context must not select different behavior.
        var roads = WeightedGraph<String, UInt>()
        let optional: KeyedEdge<String>? = roads.addEdge(from: "A", to: "B", value: 1)
        #expect(optional != nil)
        if let edge = roads.addEdge(from: "B", to: "C", value: 2) { #expect(roads[edge] == 2) }
        let forced = roads.addEdge(from: "C", to: "D", value: 3)!
        #expect(roads[forced] == 3)
        #expect(roads.edgeCount == 3)
        #expect(roads.vertexCount == 4)

        func append<Value>(_ value: Value, to graph: inout KeyedGraph<String, NoValue, Value>) -> Bool {
            graph.addEdge(from: "D", to: "E", value: value) as KeyedEdge<String>? != nil
        }
        let added = append(4, to: &roads)
        #expect(added)
    }

    @Test func addsALoopAndParallelEdges() {
        var roads = WeightedGraph<Int, Int>()
        let loop = roads.addEdge(from: 7, to: 7, value: 1)
        let parallel = roads.addEdge(from: 7, to: 7, value: 2)
        #expect(loop != parallel)
        #expect(Array(roads.vertices()) == [7])
        #expect(roads.edgeCount == 2)
    }

    @Test func verticesWithValuesStillComeFirst() {
        // There is no value to give a missing vertex.
        var modules = KeyedGraph<String, Int, NoValue>()
        modules["App"] = 1
        let missing = modules.addEdge(from: "App", to: "Core", value: NoValue())
        #expect(missing == nil)
        #expect(Array(modules.vertices()) == ["App"])
        #expect(modules.edgeCount == 0)
    }

    @Test func decodingStillRejectsAMissingEndpoint() {
        let saved = Data(#"{"vertices":[{"key":"A","value":1}],"edges":[{"source":"A","destination":"B","value":2}]}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(KeyedGraph<String, Int, Int>.self, from: saved) }
    }
}
