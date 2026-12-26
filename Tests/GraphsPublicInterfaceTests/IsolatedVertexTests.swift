import Graphs
import Testing

/// An edge list cannot mention a vertex without edges, so the vertices can come first.
struct IsolatedVertexTests {
    struct Ride: EdgeProtocol, Equatable {
        let source: String
        let destination: String
        let minutes: Int
    }

    @Test func pairsKeepIsolatedVertices() {
        let graph = InlineGraph(vertices: ["Island", "B"], edges: [("A", "B"), ("A", "C")])
        #expect(Array(graph.vertices()) == ["Island", "B", "A", "C"])
        #expect(graph.outgoingEdges(of: "A").map(\.destination) == ["B", "C"])
        #expect(graph.outDegree(of: "Island") == 0)
        #expect(graph.edgeCount == 2)
    }

    @Test func customEdgesKeepIsolatedVertices() {
        let ride = Ride(source: "A", destination: "B", minutes: 4)
        let graph = InlineGraph(vertices: ["Island"], edges: [ride, ride])
        #expect(Array(graph.vertices()) == ["Island", "A", "B"])
        #expect(graph.outgoingEdges(of: "A").map(\.minutes) == [4, 4])
    }

    @Test func pairsFromAnySequence() {
        let graph = InlineGraph(vertices: 1 ... 4, edges: (1 ..< 3).lazy.map { ($0, $0 + 1) })
        #expect(Array(graph.vertices()) == [1, 2, 3, 4])
        #expect(Array(graph.edges()) == [SimpleEdge(source: 1, destination: 2), SimpleEdge(source: 2, destination: 3)])
    }

    @Test func infersVerticesFromTheEdgesAlone() {
        let line = InlineGraph(edges: zip(0 ..< 3, 1 ... 3))
        #expect(Array(line.vertices()) == [0, 1, 2, 3])
        #expect(line.edges().map(\.destination) == [1, 2, 3])

        let ride = Ride(source: "A", destination: "B", minutes: 4)
        let graph = InlineGraph(edges: AnyIterator([ride, ride].makeIterator()))
        #expect(Array(graph.vertices()) == ["A", "B"])
        #expect(Array(graph.edges()) == [ride, ride])
    }

    @Test func repeatedVerticesCountOnce() {
        let none: [(String, String)] = []
        let graph = InlineGraph(vertices: ["A", "A", "B"], edges: none)
        #expect(Array(graph.vertices()) == ["A", "B"])
        #expect(graph.edgeCount == 0)
    }

    @Test func anEmptyListOfEdges() {
        let inferred = InlineGraph(vertices: ["A", "B"], edges: [])
        let explicit = InlineGraph<String, SimpleEdge<String>>(vertices: ["A", "B"], edges: [])
        #expect(inferred.vertexCount == 2)
        #expect(explicit.vertexCount == 2)
    }

    @Test func otherInitializersKeepTheirMeaning() {
        let rows = InlineGraph(vertices: ["A", "B"]) { $0 == "A" ? ["B"] : [] }
        #expect(rows.edgeCount == 1)
        let pairs = InlineGraph(edges: [("A", "B")])
        #expect(pairs.vertexCount == 2)
    }
}
