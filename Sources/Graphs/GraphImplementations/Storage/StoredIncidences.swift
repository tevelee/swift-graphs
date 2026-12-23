/// These stores already retain both rows. A collection return type alone
/// does not guarantee that another call yields the same incidences.
@usableFromInline
protocol StoredIncidences {}

extension CacheInOutEdges: StoredIncidences {}
extension StorageBackedAdjacencyList: StoredIncidences where EdgeStore: StoredIncidences {}
extension KeyedGraph: StoredIncidences {}

#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS || GRAPHS_ADVANCED || GRAPHS_CONNECTIVITY
    // These graphs can hand an algorithm their existing vertex index and rows.
    // Cached edges alone say nothing about a caller-supplied vertex store.
    @usableFromInline
    protocol StoredGraphInput {}
    extension InlineGraph: StoredGraphInput {}
    extension KeyedGraph: StoredGraphInput {}
    extension AcyclicGraph: StoredGraphInput {}
    extension StorageBackedAdjacencyList: StoredGraphInput where VertexStore == OrderedVertexStorage, EdgeStore: StoredIncidences {}
#endif
