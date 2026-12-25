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
protocol ScannedEdgeStorage: EdgeStorage {}
extension OrderedEdgeStorage: ScannedEdgeStorage {}
#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    extension COOEdgeStorage: ScannedEdgeStorage {}
#endif

/// A pass that needs the outgoing edges of every vertex can group one edge listing instead of scanning it for each row.
@usableFromInline
protocol ScannedIncidences: Graph where VertexDescriptor: Hashable {
    /// The outgoing edges of each vertex that has any, in the order of `outgoingEdges(of:)`.
    func groupedOutgoingEdges() -> [VertexDescriptor: [EdgeDescriptor]]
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

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS || GRAPHS_ADVANCED || GRAPHS_CONNECTIVITY
    // These graphs can hand an algorithm their existing vertex index and rows.
    // Cached edges alone say nothing about a caller-supplied vertex store.
    @usableFromInline
    protocol StoredGraphInput {}
    extension InlineGraph: StoredGraphInput {}
    extension KeyedGraph: StoredGraphInput {}
    extension StorageBackedAdjacencyList: StoredGraphInput where VertexStore == OrderedVertexStorage, EdgeStore: StoredIncidences {}
#endif
