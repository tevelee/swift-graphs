#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    import OrderedCollections

    /// A coordinate (COO) format edge storage implementation.
    ///
    /// COOEdgeStorage stores edges as coordinate pairs (source, destination) in reusable slots.
    /// This format is efficient for sparse graphs and provides good performance for edge insertion
    /// and removal operations.
    public struct COOEdgeStorage<Vertex: Hashable>: EdgeStorage {
        /// An edge descriptor for COO format edges.
        public struct Edge: Identifiable, Hashable {
            public let id: Int

            /// Creates a descriptor for the edge with this number. Use the descriptors that the storage returns instead.
            @inlinable
            public init(id: Int) {
                self.id = id
            }
        }

        @usableFromInline var slots = EdgeSlots<Vertex>()

        /// Creates a new empty COO edge storage.
        @inlinable
        public init() {}

        /// The number of live edges.
        @inlinable
        public var edgeCount: Int {
            slots.count
        }

        /// Every live edge, in slot order.
        @inlinable
        public func edges() -> OrderedSet<Edge> {
            var result: OrderedSet<Edge> = []
            result.reserveCapacity(edgeCount)
            for index in slots.records.indices where slots.records[index] != nil {
                result.updateOrAppend(Edge(id: index))
            }
            return result
        }

        /// The vertices that the edge joins, or `nil` if no live edge has this descriptor.
        @inlinable
        public func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
            slots[edge.id]
        }

        /// The edges leaving a vertex. This checks every slot.
        @inlinable
        public func outgoingEdges(of vertex: Vertex) -> OrderedSet<Edge> {
            var result: OrderedSet<Edge> = []
            for index in slots.records.indices where slots.records[index]?.source == .some(vertex) {
                result.updateOrAppend(Edge(id: index))
            }
            return result
        }

        /// The number of edges leaving a vertex. This checks every slot.
        @inlinable
        public func outDegree(of vertex: Vertex) -> Int {
            var count = 0
            for case let endpoints? in slots.records where endpoints.source == vertex {
                count += 1
            }
            return count
        }

        /// The edges entering a vertex. This checks every slot.
        @inlinable
        public func incomingEdges(of vertex: Vertex) -> OrderedSet<Edge> {
            var result: OrderedSet<Edge> = []
            for index in slots.records.indices where slots.records[index]?.destination == .some(vertex) {
                result.updateOrAppend(Edge(id: index))
            }
            return result
        }

        /// The number of edges entering a vertex. This checks every slot.
        @inlinable
        public func inDegree(of vertex: Vertex) -> Int {
            var count = 0
            for case let endpoints? in slots.records where endpoints.destination == vertex {
                count += 1
            }
            return count
        }

        /// Inserts an edge. It can receive the descriptor of an edge that was removed.
        @inlinable
        public mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge {
            Edge(id: slots.insert(from: source, to: destination))
        }

        /// Inserts an edge without evicting any live edges.
        @inlinable
        public mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge> {
            EdgeInsertion(edge: addEdge(from: source, to: destination))
        }

        /// Removes an edge. Nothing changes if no live edge has this descriptor.
        @inlinable
        public mutating func remove(edge: Edge) {
            _ = removeEdgeWithEndpoints(edge)
        }

        /// Removes a live edge and returns its former endpoints.
        @inlinable
        public mutating func removeEdgeWithEndpoints(_ edge: Edge) -> (source: Vertex, destination: Vertex)? {
            slots.remove(edge.id)
        }
    }

    extension COOEdgeStorage: Sendable where Vertex: Sendable {}
    extension COOEdgeStorage.Edge: Sendable {}

#endif
