/// These stores already retain both rows. A collection return type alone
/// does not guarantee that another call yields the same incidences.
@usableFromInline
protocol StoredIncidences {}

extension IndexedEdgeStorage: StoredIncidences {}
extension StorageBackedAdjacencyList: StoredIncidences where EdgeStore: StoredIncidences {}
extension KeyedGraph: StoredIncidences {}

/// These stores keep no rows and scan every edge for each incidence query.
/// Both list a vertex's outgoing edges in the order of `edges()`.
@usableFromInline
protocol ScannedEdgeStorage: EdgeStorage {
    /// Visits the descriptor and both endpoints together, skipping removed slots.
    func forEachStoredEdge(_ visit: (Edge, Vertex, Vertex) throws -> Void) rethrows

    /// Stops at the first qualifying pair without allocating an edge listing.
    func containsEndpoints(where predicate: (Vertex, Vertex) -> Bool) -> Bool
}

extension OrderedEdgeStorage: ScannedEdgeStorage {
    @inlinable
    func forEachStoredEdge(_ visit: (Edge, Vertex, Vertex) throws -> Void) rethrows {
        for index in _edges.indices {
            let pair = _endpoints[index]
            try visit(_edges[index], pair.source, pair.destination)
        }
    }

    @inlinable
    func containsEndpoints(where predicate: (Vertex, Vertex) -> Bool) -> Bool {
        _endpoints.contains { predicate($0.source, $0.destination) }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    extension COOEdgeStorage: ScannedEdgeStorage {
        @inlinable
        func forEachStoredEdge(_ visit: (Edge, Vertex, Vertex) throws -> Void) rethrows {
            for index in slots.records.indices {
                guard let pair = slots.records[index] else { continue }
                try visit(Edge(id: index), pair.source, pair.destination)
            }
        }

        @inlinable
        func containsEndpoints(where predicate: (Vertex, Vertex) -> Bool) -> Bool {
            for case let pair? in slots.records where predicate(pair.source, pair.destination) { return true }
            return false
        }
    }
#endif

/// Only direct storage adapters can replace repeated row queries with a pass over the stored endpoints.
@usableFromInline
protocol ScannedIncidences: Graph where VertexDescriptor: Hashable {
    associatedtype Store: ScannedEdgeStorage where Store.Vertex == VertexDescriptor, Store.Edge == EdgeDescriptor
    var edgeStorage: Store { get }
}

extension StorageBackedAdjacencyList: ScannedIncidences where EdgeStore: ScannedEdgeStorage {}

extension ScannedIncidences {
    /// The outgoing edges of each vertex that has any, in the order of `outgoingEdges(of:)`.
    @inlinable
    func groupedOutgoingEdges() -> [VertexDescriptor: [EdgeDescriptor]] { edgeStorage.groupedOutgoingEdges() }
}

@usableFromInline
typealias EndpointScan<Vertex> = ((Vertex, Vertex) -> Bool) -> Bool

@usableFromInline
typealias StoredEdgeScan<Vertex, Edge> = ((Edge, Vertex, Vertex) throws -> Void) throws -> Void

extension Graph {
    /// Preserve edge identity for checks that distinguish parallel edges.
    @inlinable
    var storedEdgeScan: StoredEdgeScan<VertexDescriptor, EdgeDescriptor>? {
        func scan<G: ScannedIncidences>(_ graph: G) -> StoredEdgeScan<VertexDescriptor, EdgeDescriptor>? {
            graph.edgeStorage.forEachStoredEdge(_:) as? StoredEdgeScan<VertexDescriptor, EdgeDescriptor>
        }
        guard let graph = self as? any ScannedIncidences else { return nil }
        return scan(graph)
    }

    /// Open the storage conformance once, keeping the per-edge predicate typed.
    @inlinable
    var endpointScan: EndpointScan<VertexDescriptor>? {
        func scan<G: ScannedIncidences>(_ graph: G) -> EndpointScan<VertexDescriptor>? {
            graph.edgeStorage.containsEndpoints(where:) as? EndpointScan<VertexDescriptor>
        }
        guard let graph = self as? any ScannedIncidences else { return nil }
        return scan(graph)
    }
}

extension ScannedEdgeStorage {
    @inlinable
    func groupedOutgoingEdges() -> [Vertex: [Edge]] {
        var rows: [Vertex: [Edge]] = [:]
        for edge in edges() {
            if let source = endpoints(of: edge)?.source { rows[source, default: []].append(edge) }
        }
        return rows
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS || GRAPHS_ISOMORPHISM || GRAPHS_CONNECTIVITY
    // These graphs can hand an algorithm their existing vertex index and rows.
    // Cached edges alone say nothing about a caller-supplied vertex store.
    @usableFromInline
    protocol StoredGraphInput {}
    extension InlineGraph: StoredGraphInput {}
    extension KeyedGraph: StoredGraphInput {}
    extension StorageBackedAdjacencyList: StoredGraphInput where VertexStore == OrderedVertexStorage, EdgeStore: StoredIncidences {}
#endif
