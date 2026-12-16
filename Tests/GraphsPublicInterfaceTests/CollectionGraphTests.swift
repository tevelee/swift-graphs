import Graphs
import Testing

struct CollectionGraphTests {
    private struct Network: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        let routes: [(from: Int, to: Int)]

        func vertices() -> Range<Int> { 0 ..< 4 }
        func edges() -> Range<Int> { routes.indices }
        func source(of edge: Int) -> Int? { routes[edge].from }
        func destination(of edge: Int) -> Int? { routes[edge].to }
        func outgoingEdges(of vertex: Int) -> [Int] { edges().filter { source(of: $0) == vertex } }
        func incomingEdges(of vertex: Int) -> [Int] { edges().filter { destination(of: $0) == vertex } }
    }

    @Test func collectionsSupplyCountsThroughProtocolRequirements() {
        func check<G: BidirectionalGraph & VertexListGraph & EdgeListGraph>(_ graph: G) where G.VertexDescriptor == Int {
            #expect(graph.vertexCount == 4)
            #expect(graph.edgeCount == 4)
            #expect(graph.outDegree(of: 0) == 3)
            #expect(graph.inDegree(of: 0) == 1)
            #expect(graph.degree(of: 0) == 4)
            #expect(graph.isIsolated(vertex: 3))
            #expect(graph.reversed().outDegree(of: 1) == 2)
            #expect(graph.shortestPath(from: 0, to: 2)?.vertices == [0, 1, 2])
        }
        check(Network(routes: [(0, 0), (0, 1), (0, 1), (1, 2)]))
    }

    private struct IndexedVertices: VertexListGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Never
        var vertexCount: Int { 42 }
        func vertices() -> Range<Int> {
            Issue.record("The stored count should avoid enumeration")
            return 0 ..< 42
        }
    }

    @Test func aCustomCountStillWins() {
        func size<G: VertexListGraph>(_ graph: G) -> Int { graph.vertexCount }
        #expect(size(IndexedVertices()) == 42)
    }
}
