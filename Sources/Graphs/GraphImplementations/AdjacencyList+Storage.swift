/// An edge store that can start empty without configuration.
///
/// Conform to enable zero-argument construction of `AdjacencyListWithEdges<Self>`
/// and its `Indexed` variant. Stores requiring configuration can still be passed
/// to `init(edgeStorage:)`.
public protocol DefaultInitializableEdgeStorage: EdgeStorage {
    /// Creates an empty edge store.
    init()
}

extension OrderedEdgeStorage: DefaultInitializableEdgeStorage {}

#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    extension CSREdgeStorage: DefaultInitializableEdgeStorage {}
    extension COOEdgeStorage: DefaultInitializableEdgeStorage {}
    extension BinaryEdgeStore: DefaultInitializableEdgeStorage {}

    extension AdjacencyList {
        /// An adjacency list with compressed sparse rows.
        public typealias CSR = AdjacencyListWithEdges<CSREdgeStorage<VertexDescriptor>>

        /// An adjacency list with coordinate list storage.
        public typealias COO = AdjacencyListWithEdges<COOEdgeStorage<VertexDescriptor>>

        /// An adjacency list with left and right child positions.
        public typealias Binary = AdjacencyListWithEdges<BinaryEdgeStore<VertexDescriptor>>
    }
#endif

extension StorageBackedAdjacencyList where EdgeStore: DefaultInitializableEdgeStorage {
    /// The same storage choices with both incidence directions indexed.
    /// For example, `AdjacencyList.CSR.Indexed()` wraps compressed rows in `CacheInOutEdges`.
    public typealias Indexed = StorageBackedAdjacencyList<VertexStore, CacheInOutEdges<EdgeStore>, VertexPropertyStore, EdgePropertyStore>
}

extension StorageBackedAdjacencyList
where
    VertexStore == OrderedVertexStorage,
    VertexPropertyStore == DictionaryPropertyMap<VertexStore.Vertex, VertexPropertyValues>,
    EdgePropertyStore == DictionaryPropertyMap<EdgeStore.Edge, EdgePropertyValues>
{
    /// Creates an empty list using the selected edge store.
    @inlinable
    public init() where EdgeStore: DefaultInitializableEdgeStorage {
        self.init(edgeStorage: .init())
    }

    /// Creates an empty list with incoming and outgoing incidence indexes.
    @inlinable
    public init<Base: DefaultInitializableEdgeStorage>() where EdgeStore == CacheInOutEdges<Base> {
        self.init(edgeStorage: Base().cacheInOutEdges())
    }
}
