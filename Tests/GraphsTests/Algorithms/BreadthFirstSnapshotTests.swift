import Testing

@testable import Graphs

@Test func breadthFirstPathProjectionsReadOnlyTheSuppliedPredecessorChain() throws {
    typealias G = InlineGraph<Int, SimpleEdge<Int>>
    let graph = G(edges: [(0, 1), (1, 2), (0, 3)])
    let visit = try #require(graph.search(from: 0, using: .bfs()).first { $0.currentVertex == 2 })
    var reads: [Int] = []
    let snapshot = BreadthFirstSearchVisits<G>.Visit(
        source: 0,
        currentVertex: 2,
        distanceProperty: visit.distanceProperty,
        predecessorEdgeProperty: visit.predecessorEdgeProperty,
        propertyMap: graph.vertexMap { vertex in
            reads.append(vertex)
            return visit.propertyMap[vertex]
        }
    )
    #expect(reads.isEmpty)
    #expect(snapshot.vertices(to: 2, in: graph) == [0, 1, 2])
    #expect(reads == [2, 1, 0])
    reads.removeAll()
    #expect(snapshot.edges(to: 2, in: graph).map(\.source) == [0, 1])
    #expect(reads == [2, 1, 0])
    reads.removeAll()
    #expect(snapshot.path(to: 2, in: graph).map(\.vertex) == [1, 2])
    #expect(reads == [2, 1, 0])
}
