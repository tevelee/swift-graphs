import Graphs
import Testing

struct EdgeSemanticsTests {
    @Test func filteredEdgesListEveryDirectionIfAnyRoadIsOneWay() throws {
        var roads = AdjacencyList()
        let a = roads.addVertex()
        let b = roads.addVertex()
        let c = roads.addVertex()
        let first = roads.addEdge(from: a, to: b)
        let oneWay = try #require(first)
        let reverse = roads.undirected().filterEdges { $0.flipped }
        #expect(reverse.edgeCount == 1)
        #expect(Array(reverse.edges()) == Array(reverse.outgoingEdges(of: b)))
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            #expect(reverse.maximumFlow(from: b, to: a, capacity: .uniform(1)).flowValue == 1)
        #endif

        roads.addEdge(from: b, to: c)
        roads.addEdge(from: c, to: c)
        let mixed = roads.undirected().filterEdges { $0.base != oneWay || $0.flipped }
        #expect(mixed.edgeCount == 5)
        #expect(Set(mixed.edges()) == Set(mixed.vertices().flatMap { mixed.outgoingEdges(of: $0) }))
        let symmetric = mixed.filterVertices { $0 != a }
        #expect(symmetric.exposesBothIncidences)
        #expect(symmetric.edgeCount == 2)
        #expect(Set(symmetric.edges().map(\.base)).count == 2)
    }

    @Test func retainingOnlyTheReverseIncidencesPreservesNonplanarity() {
        var graph = AdjacencyList()
        let vertices = (0 ..< 6).map { _ in graph.addVertex() }
        for left in vertices.prefix(3) {
            for right in vertices.suffix(3) {
                graph.addEdge(from: left, to: right)
            }
        }
        let reverse = graph.undirected().filterEdges { $0.flipped }
        #expect(reverse.edgeCount == 9)
        #expect(Array(reverse.edges()).count == 9)
        #expect(!reverse.isPlanar())
        #expect(!reverse.snapshot().isPlanar())
    }

    @Test func filteringWithoutAVertexListUsesTheOtherEndpoint() {
        struct Road: UndirectedIncidenceGraph, EdgeListGraph {
            typealias VertexDescriptor = Bool
            typealias EdgeDescriptor = Bool
            func edges() -> [Bool] { [false] }
            var edgeCount: Int { 1 }
            func outgoingEdges(of vertex: Bool) -> [Bool] { [vertex] }
            func outDegree(of vertex: Bool) -> Int { 1 }
            func source(of edge: Bool) -> Bool? { edge }
            func destination(of edge: Bool) -> Bool? { !edge }
            func edgeIdentity(of edge: Bool) -> Int { 0 }
        }
        let reverse = Road().filterEdges { $0 }
        #expect(!reverse.exposesBothIncidences)
        #expect(Array(reverse.edges()) == [true])
        #expect(Road().filterEdges { _ in true }.exposesBothIncidences)
    }
}
