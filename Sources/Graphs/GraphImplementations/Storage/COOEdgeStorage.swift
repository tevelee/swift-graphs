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

            @inlinable
            public init(id: Int) {
                self.id = id
            }
        }

        @usableFromInline var slots = EdgeSlots<Vertex>()

        /// Creates a new empty COO edge storage.
        @inlinable
        public init() {}

        @inlinable
        public var edgeCount: Int {
            slots.count
        }

        @inlinable
        public func edges() -> OrderedSet<Edge> {
            var result: OrderedSet<Edge> = []
            result.reserveCapacity(edgeCount)
            for index in slots.records.indices where slots.records[index] != nil {
                result.updateOrAppend(Edge(id: index))
            }
            return result
        }

        @inlinable
        public func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
            slots[edge.id]
        }

        @inlinable
        public func outgoingEdges(of vertex: Vertex) -> OrderedSet<Edge> {
            var result: OrderedSet<Edge> = []
            for index in slots.records.indices where slots.records[index]?.source == .some(vertex) {
                result.updateOrAppend(Edge(id: index))
            }
            return result
        }

        @inlinable
        public func outDegree(of vertex: Vertex) -> Int {
            var count = 0
            for case let endpoints? in slots.records where endpoints.source == vertex {
                count += 1
            }
            return count
        }

        @inlinable
        public func incomingEdges(of vertex: Vertex) -> OrderedSet<Edge> {
            var result: OrderedSet<Edge> = []
            for index in slots.records.indices where slots.records[index]?.destination == .some(vertex) {
                result.updateOrAppend(Edge(id: index))
            }
            return result
        }

        @inlinable
        public func inDegree(of vertex: Vertex) -> Int {
            var count = 0
            for case let endpoints? in slots.records where endpoints.destination == vertex {
                count += 1
            }
            return count
        }

        @inlinable
        public mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge {
            Edge(id: slots.insert(from: source, to: destination))
        }

        /// Inserts an edge without evicting any live edges.
        @inlinable
        public mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge> {
            EdgeInsertion(edge: addEdge(from: source, to: destination))
        }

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
