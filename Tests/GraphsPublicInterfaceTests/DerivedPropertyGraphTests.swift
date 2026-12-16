import Graphs
import Testing

struct DerivedPropertyGraphTests {
    private enum Label: VertexProperty { static let defaultValue = "" }
    private enum Cost: EdgeProperty { static let defaultValue = 0 }

    private func check<G: PropertyGraph & EdgeListGraph & IncidenceGraph>(_ graph: G) throws {
        let edge = try #require(graph.edges().first { _ in true })
        let source = try #require(graph.source(of: edge))
        #expect(graph[source][Label.self] == "Depot")
        #expect(graph[edge][Cost.self] == 7)
    }

    // Only the two individual property conformances are visible to the caller.
    private func directed<G: IncidenceGraph & VertexListGraph & EdgeListGraph & VertexPropertyGraph & EdgePropertyGraph>(_ graph: G) throws
    where G.VertexDescriptor: Hashable {
        try check(#require(graph.rootedForest()))
        let source = try #require(graph.vertices().first { _ in true })
        try check(#require(graph.rooted(at: source)))
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            try check(#require(graph.acyclicView()))
        #endif
        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            try check(graph.minimumSpanningForest(weight: .uniform(1)))
            try check(#require(graph.minimumSpanningTree(weight: .uniform(1))))
        #endif
    }

    private func undirected<G: UndirectedIncidenceGraph & VertexListGraph & EdgeListGraph & VertexPropertyGraph & EdgePropertyGraph>(_ graph: G) throws
    where G.VertexDescriptor: Hashable {
        try check(#require(graph.tree()))
    }

    @Test func derivedGraphsCombineTheTwoPropertyReaders() throws {
        var graph = AdjacencyList()
        let start = graph.addVertex { $0[Label.self] = "Depot" }
        let end = graph.addVertex()
        graph.addEdge(from: start, to: end) { $0[Cost.self] = 7 }
        try directed(graph)
        try undirected(graph.undirected())
    }
}
