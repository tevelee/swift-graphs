import Graphs
import Testing

struct SpanningMultiplicityTests {
    private func check<G: UndirectedIncidenceGraph & VertexListGraph & EdgeListGraph>(_ graph: G) throws
    where G.VertexDescriptor == Int, G.EdgeDescriptor: Hashable {
        let representative = try #require(graph.edges().first { _ in true })
        let explicit = try #require(MinimumSpanningForest(in: graph, vertices: [0, 1], edges: [representative], totalWeight: 3))
        var forests = [explicit]
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            forests.append(graph.minimumSpanningForest(using: .kruskal(weight: .uniform(3))))
            forests.append(graph.minimumSpanningForest(using: .boruvka(weight: .uniform(3))))
            forests.append(graph.minimumSpanningForest(using: .prim(weight: .uniform(3))))
        #endif

        for forest in forests {
            #expect(forest.edgeCount == 1)
            #expect(forest.totalWeight == 3)
            for vertex in [0, 1] {
                let edge = try #require(forest.edge(from: vertex, to: 1 - vertex))
                #expect(forest.outgoingEdges(of: vertex) == [edge])
                #expect(forest.incomingEdges(of: 1 - vertex) == [edge])
                #expect(forest.outDegree(of: vertex) == 1)
                #expect(forest.inDegree(of: 1 - vertex) == 1)
                #expect(forest.source(of: edge) == vertex)
                #expect(forest.destination(of: edge) == 1 - vertex)
                #expect(forest.edgeIdentity(of: edge) == graph.edgeIdentity(of: representative))
            }
        }
    }

    @Test func oneSelectedLinkHasOnlyOneIncidenceInEachDirection() throws {
        let roads = InlineGraph(edges: [(0, 1), (0, 1), (0, 1)]).indexingIncomingEdges().undirected()
        #expect(roads.outDegree(of: 0) == 3)
        try check(roads)
        try check(roads.reversed())
        try check(roads.memoized())
        try check(roads.filterVertices { _ in true })
        try check(roads.orderingOutgoingEdges { _, _ in false })
        try check(roads.indexingIncomingEdges())
    }
}
