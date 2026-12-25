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

    extension EdgeStorage {
        /// Creates empty compressed sparse rows.
        @inlinable
        public static func csr<V>() -> Self where Self == CSREdgeStorage<V> {
            .init()
        }

        /// Creates an empty coordinate list.
        @inlinable
        public static func coo<V>() -> Self where Self == COOEdgeStorage<V> {
            .init()
        }

        /// Creates empty storage with left and right child positions.
        @inlinable
        public static func binary<V>() -> Self where Self == BinaryEdgeStore<V> {
            .init()
        }
    }

    // When the expected type is already indexed, Swift looks up the first factory
    // in `.csr().indexed()` on the wrapper instead of on `EdgeStorage`.
    extension IndexedEdgeStorage {
        /// Starts an indexed store with empty compressed sparse rows.
        @inlinable
        public static func csr<V>() -> Base where Base == CSREdgeStorage<V> {
            .init()
        }

        /// Starts an indexed store with an empty coordinate list.
        @inlinable
        public static func coo<V>() -> Base where Base == COOEdgeStorage<V> {
            .init()
        }

        /// Starts an indexed store with empty left and right child positions.
        @inlinable
        public static func binary<V>() -> Base where Base == BinaryEdgeStore<V> {
            .init()
        }
    }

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
    /// For example, `AdjacencyList.CSR.Indexed()` wraps compressed rows in `IndexedEdgeStorage`.
    public typealias Indexed = StorageBackedAdjacencyList<VertexStore, IndexedEdgeStorage<EdgeStore>, VertexPropertyStore, EdgePropertyStore>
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
    public init<Base: DefaultInitializableEdgeStorage>() where EdgeStore == IndexedEdgeStorage<Base> {
        self.init(edgeStorage: Base().indexed())
    }
}

extension EdgeStorage {
    /// Indexes both incidence directions of this edge store. For example,
    /// `AdjacencyList.with(edges: .csr().indexed())` indexes compressed rows.
    @inlinable
    public func indexed() -> IndexedEdgeStorage<Self> {
        IndexedEdgeStorage(base: self)
    }
}

extension IndexedEdgeStorage {
    /// Starts an indexed store with empty, insertion-ordered edges.
    @inlinable
    public static func ordered<V>() -> Base where Base == OrderedEdgeStorage<V> {
        .init()
    }
}

extension AdjacencyList {
    /// Creates a list with the selected stores and dictionary property maps.
    /// Omit `vertices` to start with empty ordered vertices and an empty edge store.
    /// Each endpoint in `edges` must belong to `vertices`.
    @inlinable
    public static func with<V: VertexStorage, E: EdgeStorage<V.Vertex>>(
        vertices: V = OrderedVertexStorage(),
        edges: E
    ) -> AdjacencyListWithStores<V, E> {
        .init(vertexStorage: vertices, edgeStorage: edges)
    }

    /// Uses the supplied vertices with empty, indexed, insertion-ordered edges.
    @inlinable
    public static func with<V: VertexStorage>(vertices: V) -> AdjacencyListWithStores<V, IndexedOrderedEdgeStorage<V.Vertex>> {
        .init(vertexStorage: vertices, edgeStorage: .init())
    }
}
