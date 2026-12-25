import OrderedCollections

/// An adjacency-list graph with caller-selected storage adapters.
///
/// This implementation uses separate storage for vertices and edges, providing
/// efficient access to neighbors and good space complexity for sparse graphs.
/// The implementation is generic over storage types, allowing for different
/// performance characteristics.
///
/// - Note: This implementation is optimized for sparse graphs where most vertex pairs
///   are not connected. For dense graphs, consider using `AdjacencyMatrix` instead.
public struct StorageBackedAdjacencyList<
    VertexStore: VertexStorage,
    EdgeStore: EdgeStorage<VertexStore.Vertex>,
    VertexPropertyStore: MutablePropertyMap<VertexStore.Vertex, VertexPropertyValues>,
    EdgePropertyStore: MutablePropertyMap<EdgeStore.Edge, EdgePropertyValues>
> {
    @usableFromInline
    var vertexStorage: VertexStore
    @usableFromInline
    var edgeStorage: EdgeStore
    @usableFromInline
    var vertexPropertyStorage: VertexPropertyStore
    @usableFromInline
    var edgePropertyStorage: EdgePropertyStore

    /// Creates a new adjacency list with the specified storage components.
    ///
    /// - Parameters:
    ///   - vertexStorage: The storage for vertices.
    ///   - edgeStorage: The storage for edges.
    ///   - vertexPropertyStorage: The property storage for vertices.
    ///   - edgePropertyStorage: The property storage for edges.
    @inlinable
    public init(
        vertexStorage: VertexStore,
        edgeStorage: EdgeStore,
        vertexPropertyStorage: VertexPropertyStore,
        edgePropertyStorage: EdgePropertyStore
    ) {
        self.vertexStorage = vertexStorage
        self.edgeStorage = edgeStorage
        self.vertexPropertyStorage = vertexPropertyStorage
        self.edgePropertyStorage = edgePropertyStorage
    }
}

/// An adjacency list with caller-selected stores and dictionary property maps
/// keyed by each store's descriptors.
public typealias AdjacencyListWithStores<Vertices: VertexStorage, Edges: EdgeStorage<Vertices.Vertex>> = StorageBackedAdjacencyList<
    Vertices, Edges,
    DictionaryPropertyMap<Vertices.Vertex, VertexPropertyValues>,
    DictionaryPropertyMap<Edges.Edge, EdgePropertyValues>
>

/// An adjacency list with caller-selected edge storage, ordered vertices and
/// dictionary property maps keyed by the corresponding descriptors.
public typealias AdjacencyListWithEdges<Store: EdgeStorage<OrderedVertexStorage.Vertex>> = StorageBackedAdjacencyList<
    OrderedVertexStorage,
    Store,
    DictionaryPropertyMap<Store.Vertex, VertexPropertyValues>,
    DictionaryPropertyMap<Store.Edge, EdgePropertyValues>
>

/// The general-purpose adjacency-list graph.
///
/// Vertices and edges iterate in insertion order. Both incidence directions
/// are indexed, and vertex and edge properties are stored in dictionaries.
public typealias AdjacencyList = AdjacencyListWithEdges<IndexedOrderedEdgeStorage<OrderedVertexStorage.Vertex>>

extension AdjacencyList {
    /// Creates an empty adjacency list with indexed, insertion-ordered edges.
    @inlinable
    public init() {
        self.init(edgeStorage: .init())
    }
}

extension StorageBackedAdjacencyList
where
    VertexStore == OrderedVertexStorage,
    VertexPropertyStore == DictionaryPropertyMap<VertexStore.Vertex, VertexPropertyValues>,
    EdgePropertyStore == DictionaryPropertyMap<EdgeStore.Edge, EdgePropertyValues>
{
    /// Creates a new adjacency list with the specified edge store and default other components.
    ///
    /// - Parameter edgeStorage: The edge storage to use.
    @inlinable
    public init(edgeStorage: EdgeStore) {
        self.init(vertexStorage: .ordered(), edgeStorage: edgeStorage)
    }
}

extension StorageBackedAdjacencyList
where
    VertexPropertyStore == DictionaryPropertyMap<VertexStore.Vertex, VertexPropertyValues>,
    EdgePropertyStore == DictionaryPropertyMap<EdgeStore.Edge, EdgePropertyValues>
{
    /// Uses the supplied stores and starts with empty dictionary property maps.
    /// Every endpoint in the edge store must be present in the vertex store.
    @inlinable
    public init(vertexStorage: VertexStore, edgeStorage: EdgeStore) {
        self.init(
            vertexStorage: vertexStorage,
            edgeStorage: edgeStorage,
            vertexPropertyStorage: .init(defaultValue: .init()),
            edgePropertyStorage: .init(defaultValue: .init())
        )
    }
}

extension StorageBackedAdjacencyList: Graph {
    public typealias VertexDescriptor = VertexStore.Vertex
    public typealias EdgeDescriptor = EdgeStore.Edge
}

extension StorageBackedAdjacencyList {
    /// A vertex descriptor in this list.
    public typealias Vertex = VertexDescriptor
    /// An edge descriptor in this list.
    public typealias Edge = EdgeDescriptor
}

extension StorageBackedAdjacencyList: IncidenceGraph {
    public typealias OutgoingEdges = EdgeStore.OutgoingEdges

    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges {
        edgeStorage.outgoingEdges(of: vertex)
    }

    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? {
        edgeStorage.endpoints(of: edge)?.source
    }

    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? {
        edgeStorage.endpoints(of: edge)?.destination
    }

    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int {
        edgeStorage.outDegree(of: vertex)
    }
}
extension StorageBackedAdjacencyList: BidirectionalGraph {
    public typealias IncomingEdges = EdgeStore.IncomingEdges

    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges {
        edgeStorage.incomingEdges(of: vertex)
    }

    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int {
        edgeStorage.inDegree(of: vertex)
    }
}
extension StorageBackedAdjacencyList: VertexListGraph {
    public typealias Vertices = VertexStore.Vertices

    @inlinable
    public func vertices() -> Vertices {
        vertexStorage.vertices()
    }

    @inlinable
    public var vertexCount: Int {
        vertexStorage.vertexCount
    }
}
extension StorageBackedAdjacencyList: EdgeListGraph {
    public typealias Edges = EdgeStore.Edges

    @inlinable
    public func edges() -> Edges {
        edgeStorage.edges()
    }

    @inlinable
    public var edgeCount: Int {
        edgeStorage.edgeCount
    }
}
extension StorageBackedAdjacencyList: AdjacencyGraph {}

/// Looks up an edge by scanning the edges that leave its source.
extension StorageBackedAdjacencyList: EdgeLookupGraph {}

extension StorageBackedAdjacencyList: MutableGraph {
    @discardableResult
    @inlinable
    public mutating func addVertex() -> VertexDescriptor {
        vertexStorage.addVertex()
    }

    @discardableResult
    @inlinable
    public mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        guard vertexStorage.contains(source), vertexStorage.contains(destination) else { return nil }
        let insertion = edgeStorage.addEdgeWithChanges(from: source, to: destination)
        return apply(insertion)
    }

    @inlinable
    mutating func apply(_ insertion: EdgeInsertion<VertexDescriptor, EdgeDescriptor>) -> EdgeDescriptor {
        for removed in insertion.removedEdges {
            edgePropertyStorage.removeValue(forKey: removed.edge, defaultValue: .init())
        }
        return insertion.edge
    }

    #if swift(>=6.2)
        /// Removes an edge and its properties.
        @inlinable
        public mutating func remove(edge: consuming EdgeDescriptor) {
            edgeStorage.remove(edge: edge)
            edgePropertyStorage.removeValue(forKey: edge, defaultValue: .init())
        }

        /// Removes a vertex, its incident edges and their properties.
        @inlinable
        public mutating func remove(vertex: consuming VertexDescriptor) {
            edgeStorage.removeIncidentEdges(of: vertex, properties: &edgePropertyStorage)
            edgeStorage.removeIsolatedVertex(vertex)
            vertexStorage.remove(vertex: vertex)
            vertexPropertyStorage.removeValue(forKey: vertex, defaultValue: .init())
        }
    #else
        /// Removes an edge and its properties.
        @inlinable
        public mutating func remove(edge: EdgeDescriptor) {
            edgeStorage.remove(edge: edge)
            edgePropertyStorage.removeValue(forKey: edge, defaultValue: .init())
        }

        /// Removes a vertex, its incident edges and their properties.
        @inlinable
        public mutating func remove(vertex: VertexDescriptor) {
            edgeStorage.removeIncidentEdges(of: vertex, properties: &edgePropertyStorage)
            edgeStorage.removeIsolatedVertex(vertex)
            vertexStorage.remove(vertex: vertex)
            vertexPropertyStorage.removeValue(forKey: vertex, defaultValue: .init())
        }
    #endif
}
extension StorageBackedAdjacencyList: PropertyGraph {
    public typealias VertexProperties = VertexPropertyStore.Value
    public typealias EdgeProperties = EdgePropertyStore.Value

    #if compiler(>=6.2)
        @inlinable
        public subscript(vertex: VertexDescriptor) -> VertexProperties {
            set { vertexPropertyStorage[vertex] = newValue }
            _read { yield vertexPropertyStorage[vertex] }
            _modify { yield &vertexPropertyStorage[vertex] }
        }

        @inlinable
        public subscript(edge: EdgeDescriptor) -> EdgeProperties {
            set { edgePropertyStorage[edge] = newValue }
            _read { yield edgePropertyStorage[edge] }
            _modify { yield &edgePropertyStorage[edge] }
        }
    #else
        @inlinable
        public subscript(vertex: VertexDescriptor) -> VertexProperties {
            get { vertexPropertyStorage[vertex] }
            set { vertexPropertyStorage[vertex] = newValue }
        }

        @inlinable
        public subscript(edge: EdgeDescriptor) -> EdgeProperties {
            get { edgePropertyStorage[edge] }
            set { edgePropertyStorage[edge] = newValue }
        }
    #endif
}
extension StorageBackedAdjacencyList: MutablePropertyGraph {}
extension StorageBackedAdjacencyList: BinaryIncidenceGraph where EdgeStore: BinaryEdgeStorage {
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? {
        edgeStorage.leftEdge(of: vertex)
    }

    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? {
        edgeStorage.rightEdge(of: vertex)
    }
}
extension StorageBackedAdjacencyList: MutableBinaryIncidenceGraph where EdgeStore: BinaryEdgeStorage {
    /// Sets the left child when both vertices are live.
    @discardableResult
    @inlinable
    public mutating func setLeftNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor? {
        setNeighbor(of: parent, at: .left, to: child)
    }

    /// Sets the right child when both vertices are live.
    @discardableResult
    @inlinable
    public mutating func setRightNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor? {
        setNeighbor(of: parent, at: .right, to: child)
    }

    @inlinable
    mutating func setNeighbor(of parent: VertexDescriptor, at position: BinaryChildPosition, to child: VertexDescriptor) -> EdgeDescriptor? {
        guard vertexStorage.contains(parent), vertexStorage.contains(child),
            let insertion = edgeStorage.setChild(of: parent, at: position, to: child)
        else { return nil }
        return apply(insertion)
    }
}

extension StorageBackedAdjacencyList: Sendable
where
    VertexStore: Sendable,
    EdgeStore: Sendable,
    VertexPropertyStore: Sendable,
    EdgePropertyStore: Sendable
{}
