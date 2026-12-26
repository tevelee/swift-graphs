import Graphs
import Testing

struct ValuelessEdgeTests {
    @Test func existingVerticesAreConnectedWithoutAValue() {
        var modules = KeyedGraph<String, Int, NoValue>()
        modules["App"] = 1
        modules["Core"] = 4
        let edge: KeyedEdge<String>? = modules.addEdge(from: "App", to: "Core")

        #expect(edge != nil)
        #expect(modules.edges() == [edge])
        #expect(modules.addEdge(from: "App", to: "Missing") == nil)
        #expect(modules.vertexCount == 2)
    }

    @Test func missingVerticesAreAddedWhenTheyHaveNoValueEither() {
        var roads = KeyedGraph<String, NoValue, NoValue>()
        let edge = roads.addEdge(from: "A", to: "B")

        #expect(edge.source == "A")
        #expect(Array(roads.vertices()) == ["A", "B"])
    }

    @Test func genericCodeCanEditTheEdges() {
        func connect<G: EdgeMutableGraph>(_ graph: inout G, _ pair: (G.VertexDescriptor, G.VertexDescriptor)) -> G.EdgeDescriptor? {
            graph.addEdge(from: pair.0, to: pair.1)
        }
        var modules = KeyedGraph<String, Int, NoValue>()
        modules["App"] = 1
        modules["Core"] = 4

        #expect(connect(&modules, ("App", "Core")) != nil)
        #expect(connect(&modules, ("App", "Missing")) == nil)
        #expect(modules.edgeCount == 1)
    }
}
