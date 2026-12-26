#if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
    import OrderedCollections

    /// A bipartite adjacency-list graph with caller-selected storage adapters.
    ///
    /// This implementation maintains separate storage for left and right partitions,
    /// ensuring that edges only connect vertices from different partitions.
    public struct StorageBackedBipartiteAdjacencyList<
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

        /// Maps vertices to their partition.
        @usableFromInline
        var vertexPartitions: [VertexStore.Vertex: BipartitePartition] = [:]

        /// Creates a new bipartite adjacency list with the specified storage components.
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

    /// A bipartite adjacency list with ordered vertices and a caller-selected edge store.
    public typealias BipartiteAdjacencyListWithEdges<Store: EdgeStorage<OrderedVertexStorage.Vertex>> = StorageBackedBipartiteAdjacencyList<
        OrderedVertexStorage,
        Store,
        DictionaryPropertyMap<Store.Vertex, VertexPropertyValues>,
        DictionaryPropertyMap<Store.Edge, EdgePropertyValues>
    >

    /// The general-purpose bipartite adjacency-list graph.
    public typealias BipartiteAdjacencyList = StorageBackedBipartiteAdjacencyList<
        OrderedVertexStorage,
        OrderedEdgeStorage<OrderedVertexStorage.Vertex>,
        DictionaryPropertyMap<OrderedVertexStorage.Vertex, VertexPropertyValues>,
        DictionaryPropertyMap<OrderedEdgeStorage<OrderedVertexStorage.Vertex>.Edge, EdgePropertyValues>
    >

    // MARK: - Convenience Initializers

    extension StorageBackedBipartiteAdjacencyList
    where
        VertexStore == OrderedVertexStorage,
        EdgeStore == OrderedEdgeStorage<OrderedVertexStorage.Vertex>,
        VertexPropertyStore == DictionaryPropertyMap<OrderedVertexStorage.Vertex, VertexPropertyValues>,
        EdgePropertyStore == DictionaryPropertyMap<OrderedEdgeStorage<OrderedVertexStorage.Vertex>.Edge, EdgePropertyValues>
    {
        /// Creates a new empty bipartite adjacency list with default storage types.
        ///
        /// - Returns: A new empty bipartite adjacency list
        @inlinable
        public init()
        where
            Self == StorageBackedBipartiteAdjacencyList<
                OrderedVertexStorage,
                OrderedEdgeStorage<OrderedVertexStorage.Vertex>,
                DictionaryPropertyMap<OrderedVertexStorage.Vertex, VertexPropertyValues>,
                DictionaryPropertyMap<OrderedEdgeStorage<OrderedVertexStorage.Vertex>.Edge, EdgePropertyValues>
            >
        {
            self = Self.with(edges: .ordered())
        }
    }

    extension BipartiteAdjacencyList {
        /// Creates a bipartite list with empty partitions. Supply an empty edge store.
        @inlinable
        public static func with<Store: EdgeStorage<VertexDescriptor>>(edges: Store) -> BipartiteAdjacencyListWithEdges<Store> {
            .init(
                vertexStorage: .ordered(),
                edgeStorage: edges,
                vertexPropertyStorage: .init(defaultValue: .init()),
                edgePropertyStorage: .init(defaultValue: .init())
            )
        }
    }

    extension StorageBackedBipartiteAdjacencyList {
        /// A vertex descriptor in either partition.
        public typealias Vertex = VertexDescriptor
        /// An edge descriptor in this list.
        public typealias Edge = EdgeDescriptor
    }

    // MARK: - Protocol Conformances

    extension StorageBackedBipartiteAdjacencyList: Graph {
        public typealias VertexDescriptor = VertexStore.Vertex
        public typealias EdgeDescriptor = EdgeStore.Edge
    }

    extension StorageBackedBipartiteAdjacencyList: IncidenceGraph {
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

    extension StorageBackedBipartiteAdjacencyList: BidirectionalGraph {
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

    extension StorageBackedBipartiteAdjacencyList: VertexListGraph {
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

    extension StorageBackedBipartiteAdjacencyList: EdgeListGraph {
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

    extension StorageBackedBipartiteAdjacencyList: AdjacencyGraph {}
    extension StorageBackedBipartiteAdjacencyList: EdgeLookupGraph {}

    extension StorageBackedBipartiteAdjacencyList: PropertyGraph {
        public typealias VertexProperties = VertexPropertyValues
        public typealias EdgeProperties = EdgePropertyValues

        // Use the same compiler fallback as DictionaryPropertyMap.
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

    extension StorageBackedBipartiteAdjacencyList: MutablePropertyGraph {}

    extension StorageBackedBipartiteAdjacencyList: BipartiteGraph {
        public typealias PartitionVertices = [VertexDescriptor]

        @inlinable
        public func leftPartition() -> PartitionVertices {
            vertexPartitions.compactMap { vertex, partition in
                partition == .left ? vertex : nil
            }
        }

        @inlinable
        public func rightPartition() -> PartitionVertices {
            vertexPartitions.compactMap { vertex, partition in
                partition == .right ? vertex : nil
            }
        }

        @inlinable
        public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
            vertexPartitions[vertex]
        }
    }

    extension StorageBackedBipartiteAdjacencyList: MutableBipartiteGraph {

        @discardableResult
        @inlinable
        public mutating func addVertex(to partition: BipartitePartition) -> VertexDescriptor {
            let vertex = vertexStorage.addVertex()
            vertexPartitions[vertex] = partition
            return vertex
        }

        @inlinable
        public mutating func move(vertex: VertexDescriptor, to newPartition: BipartitePartition) {
            guard let partition = vertexPartitions[vertex], partition != newPartition else { return }
            // Every neighbor is in the new partition, so each incident edge would join one partition.
            edgeStorage.removeIncidentEdges(of: vertex, properties: &edgePropertyStorage)
            vertexPartitions[vertex] = newPartition
        }

        @discardableResult
        @inlinable
        public mutating func addVertex() -> VertexDescriptor {
            // Default to left partition for backward compatibility
            addVertex(to: .left)
        }

        #if swift(>=6.2)
            /// Removes a vertex, its incident edges and their properties.
            @inlinable
            public mutating func remove(vertex: consuming VertexDescriptor) {
                edgeStorage.removeIncidentEdges(of: vertex, properties: &edgePropertyStorage)
                edgeStorage.removeIsolatedVertex(vertex)

                vertexPartitions.removeValue(forKey: vertex)
                vertexStorage.remove(vertex: vertex)
                vertexPropertyStorage.removeValue(forKey: vertex, defaultValue: .init())
            }
        #else
            /// Removes a vertex, its incident edges and their properties.
            @inlinable
            public mutating func remove(vertex: VertexDescriptor) {
                edgeStorage.removeIncidentEdges(of: vertex, properties: &edgePropertyStorage)
                edgeStorage.removeIsolatedVertex(vertex)

                vertexPartitions.removeValue(forKey: vertex)
                vertexStorage.remove(vertex: vertex)
                vertexPropertyStorage.removeValue(forKey: vertex, defaultValue: .init())
            }
        #endif

        @discardableResult
        @inlinable
        public mutating func addEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            // Ensure vertices exist and are in different partitions
            guard vertexStorage.contains(source),
                vertexStorage.contains(destination),
                let sourcePartition = vertexPartitions[source],
                let destPartition = vertexPartitions[destination],
                sourcePartition != destPartition
            else {
                return nil
            }

            let insertion = edgeStorage.addEdgeWithChanges(from: source, to: destination)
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
        #else
            /// Removes an edge and its properties.
            @inlinable
            public mutating func remove(edge: EdgeDescriptor) {
                edgeStorage.remove(edge: edge)
                edgePropertyStorage.removeValue(forKey: edge, defaultValue: .init())
            }
        #endif
    }

    extension StorageBackedBipartiteAdjacencyList: MutableGraph {}

    extension StorageBackedBipartiteAdjacencyList: ScannedIncidences where EdgeStore: ScannedEdgeStorage {
        @inlinable
        func groupedOutgoingEdges() -> [VertexDescriptor: [EdgeDescriptor]] { edgeStorage.groupedOutgoingEdges() }
    }

    extension StorageBackedBipartiteAdjacencyList: Sendable
    where
        VertexStore: Sendable,
        VertexStore.Vertex: Sendable,
        EdgeStore: Sendable,
        VertexPropertyStore: Sendable,
        EdgePropertyStore: Sendable
    {}
#endif
