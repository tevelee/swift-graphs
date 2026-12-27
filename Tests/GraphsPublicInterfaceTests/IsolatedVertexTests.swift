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

    @Test func appendsCustomEdgesWithClosurePayloadsInOrder() {
        struct Service: EdgeProtocol {
            let source: String
            let destination: String
            let fare: (Int) -> Int
        }
        func insert<E: EdgeProtocol<String>>(_ edge: E, into graph: inout InlineGraph<String, E>) -> E {
            graph.addEdge(edge)
        }

        let local = Service(source: "A", destination: "B", fare: { $0 * 2 })
        var graph = InlineGraph(vertices: ["Island"], edges: [local])
        let express = insert(Service(source: "A", destination: "B", fare: { $0 * 3 }), into: &graph)
        graph.addEdge(Service(source: "C", destination: "D", fare: { _ in 5 }))

        #expect(express.fare(2) == 6)
        #expect(Array(graph.vertices()) == ["Island", "A", "B", "C", "D"])
        #expect(graph.outgoingEdges(of: "A").map { $0.fare(2) } == [4, 6])
        #expect(graph.outDegree(of: "D") == 0)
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

    @Test func optionalEndpointsInPairLiteralsUseTheGraphVertexType() {
        let graph = InlineGraph<Int?, SimpleEdge<Int?>>(vertices: [3, nil], edges: [(nil, 1), (1, 2), (nil, 1)])
        #expect(Array(graph.vertices()) == [3, nil, 1, 2])
        #expect(graph.outgoingEdges(of: nil).map(\.destination) == [1, 1])
        #expect(graph.outgoingEdges(of: 1).map(\.destination) == [2])
    }

    @Test func aPairFactoryAcceptsLabeledArraysAndPreservesIsolatedVertices() {
        typealias Line = InlineGraph<Int, SimpleEdge<Int>>
        let build: ([Int], [(source: Int, destination: Int)]) -> Line = Line.init(vertices:edges:)
        let graph = build([3], [(1, 2)])
        #expect(Array(graph.vertices()) == [3, 1, 2])
        #expect(graph.edges().map(\.destination) == [2])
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
