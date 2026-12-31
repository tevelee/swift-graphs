import Graphs
import Testing

struct StoredPathVerificationTests {
    private enum Length: EdgeProperty { static let defaultValue = 1 }
    private enum Name: VertexProperty { static let defaultValue = "" }

    private final class Roads: EdgeStorage {
        typealias Vertex = OrderedVertexStorage.Vertex
        typealias Edge = OrderedEdgeStorage<Vertex>.Edge

        private var store = OrderedEdgeStorage<Vertex>()
        var rows = 0
        var lookups = 0
        var cancelOnLookup = false

        var edgeCount: Int { store.edgeCount }
        func edges() -> UniqueElements<Edge> { store.edges() }
        func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
            lookups += 1
            if cancelOnLookup { withUnsafeCurrentTask { $0?.cancel() } }
            return store.endpoints(of: edge)
        }

        func outgoingEdges(of vertex: Vertex) -> [Edge] {
            rows += 1
            return store.outgoingEdges(of: vertex)
        }

        func incomingEdges(of vertex: Vertex) -> [Edge] {
            rows += 1
            return store.incomingEdges(of: vertex)
        }

        func outDegree(of vertex: Vertex) -> Int { store.outDegree(of: vertex) }
        func inDegree(of vertex: Vertex) -> Int { store.inDegree(of: vertex) }
        func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge> {
            store.addEdgeWithChanges(from: source, to: destination)
        }

        func remove(edge: Edge) { store.remove(edge: edge) }
    }

    @Test func viewsThatPreserveTheEdgesNeedNoIncidenceRows() throws {
        let roads = Roads()
        var graph = AdjacencyList.with(edges: roads)
        let a = graph.addVertex()
        let b = graph.addVertex()
        let first = graph.addEdge(from: a, to: b)
        let edge = try #require(first)
        graph.addEdge(from: a, to: b)
        let path = try #require(GraphPath(from: a, edges: [edge], in: graph))
        let reverse = try #require(GraphPath(from: b, edges: [edge], in: graph.reversed()))
        let jobs = try #require(graph.bipartiteView { $0 == a ? .left : .right })
        let named = graph.withVertexProperty(for: Name.self) { _, _ in "" }
            .withEdgeProperty(for: Length.self) { _, _ in 1 }
        roads.rows = 0
        try path.verify(in: graph)
        try path.verify(in: jobs)
        try named.withTaskCancellation { try reverse.verify(in: $0.reversed()) }
        #expect(roads.rows == 0)

        let filtered = graph.filterEdges { $0 != edge }
        #expect(throws: VerificationError.invalidPath) { try path.verify(in: filtered) }
        graph.remove(edge: edge)
        #expect(throws: VerificationError.invalidPath) { try reverse.verify(in: graph.reversed()) }
    }

    @Test func cancellationDuringTheFirstLookupSkipsTheSecond() async throws {
        try await Task {
            let roads = Roads()
            var graph = AdjacencyList.with(edges: roads)
            let a = graph.addVertex()
            let b = graph.addVertex()
            let first = graph.addEdge(from: a, to: b)
            let edge = try #require(first)
            let path = try #require(GraphPath(from: a, edges: [edge], in: graph))
            let view = try graph.withTaskCancellation { $0 }
            roads.rows = 0
            roads.lookups = 0
            roads.cancelOnLookup = true
            #expect(throws: CancellationError.self) { try path.verify(in: view) }
            #expect(roads.rows == 0)
            #expect(roads.lookups == 1)
        }.value
    }
}
