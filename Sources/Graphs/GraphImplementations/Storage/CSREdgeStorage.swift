#if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
    import OrderedCollections

    /// A compressed sparse row (CSR) format edge storage implementation.
    ///
    /// CSREdgeStorage provides efficient storage for sparse graphs using the CSR format,
    /// which is optimized for graph algorithms that need to iterate over outgoing edges
    /// of vertices. This format provides excellent cache locality for traversal operations.
    public struct CSREdgeStorage<Vertex: Hashable>: EdgeStorage {
        /// An edge descriptor for CSR format edges.
        public struct Edge: Identifiable, Hashable {
            public let id: Int

            @inlinable
            public init(id: Int) {
                self.id = id
            }
        }

        /// Creates a new empty CSR edge storage.
        @inlinable
        public init() {}

        @usableFromInline
        var vertexIndex: OrderedDictionary<Vertex, Int> = [:]
        // A row never straddles blocks. An edit shifts only the suffix of one
        // block, even when the source is the first vertex of a large graph.
        @usableFromInline
        struct RowBlock: Sendable {
            @inlinable static var capacity: Int { 64 }
            @usableFromInline var offsets = Array(repeating: 0, count: capacity + 1)
            @usableFromInline var ids: [Int] = []

            @inlinable init() {}

            @inlinable func edges(in row: Int) -> ArraySlice<Int> {
                ids[offsets[row] ..< offsets[row + 1]]
            }

            @inlinable mutating func append(_ id: Int, to row: Int) {
                ids.insert(id, at: offsets[row + 1])
                for i in (row + 1) ..< offsets.count { offsets[i] += 1 }
            }

            @inlinable mutating func remove(_ id: Int, from row: Int) {
                guard let position = edges(in: row).firstIndex(of: id) else { return }
                ids.remove(at: position)
                for i in (row + 1) ..< offsets.count { offsets[i] -= 1 }
            }
        }

        @usableFromInline var blocks: [RowBlock] = []
        @usableFromInline
        var edgeSources: [Vertex] = []
        @usableFromInline
        var edgeDestinations: [Vertex] = []
        @usableFromInline
        var alive: OrderedSet<Int> = []
        @usableFromInline
        var freeList: [Int] = []
        @usableFromInline
        var incomingBuckets: OrderedDictionary<Vertex, OrderedSet<Int>> = [:]

        @inlinable
        public var edgeCount: Int { alive.count }

        @inlinable
        public func edges() -> OrderedSet<Edge> {
            var result: OrderedSet<Edge> = []
            result.reserveCapacity(alive.count)
            for id in alive { result.updateOrAppend(Edge(id: id)) }
            return result
        }

        @inlinable
        public func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
            let id = edge.id
            guard id >= 0 && id < edgeSources.count else { return nil }
            if !alive.contains(id) { return nil }
            return (edgeSources[id], edgeDestinations[id])
        }

        @inlinable
        public func outgoingEdges(of vertex: Vertex) -> OrderedSet<Edge> {
            guard let index = vertexIndex[vertex] else { return [] }
            let row = blocks[index / RowBlock.capacity].edges(in: index % RowBlock.capacity)
            var result: OrderedSet<Edge> = []
            result.reserveCapacity(row.count)
            for id in row { result.updateOrAppend(Edge(id: id)) }
            return result
        }

        @inlinable
        public func outDegree(of vertex: Vertex) -> Int {
            guard let index = vertexIndex[vertex] else { return 0 }
            return blocks[index / RowBlock.capacity].edges(in: index % RowBlock.capacity).count
        }

        @inlinable
        public func incomingEdges(of vertex: Vertex) -> OrderedSet<Edge> {
            guard let bucket = incomingBuckets[vertex] else { return [] }
            var result: OrderedSet<Edge> = []
            result.reserveCapacity(bucket.count)
            for edgeId in bucket {
                result.updateOrAppend(Edge(id: edgeId))
            }
            return result
        }

        @inlinable
        public func inDegree(of vertex: Vertex) -> Int {
            incomingBuckets[vertex]?.count ?? 0
        }

        @usableFromInline
        mutating func ensureIndex(for vertex: Vertex) -> Int {
            if let existingIndex = vertexIndex[vertex] { return existingIndex }
            let newIndex = vertexIndex.count
            vertexIndex[vertex] = newIndex
            if newIndex % RowBlock.capacity == 0 { blocks.append(RowBlock()) }
            return newIndex
        }

        @inlinable
        public mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge {
            let edgeId: Int
            if let reusedId = freeList.popLast() {
                edgeId = reusedId
                edgeSources[edgeId] = source
                edgeDestinations[edgeId] = destination
            } else {
                edgeId = edgeSources.count
                edgeSources.append(source)
                edgeDestinations.append(destination)
            }
            alive.updateOrAppend(edgeId)

            let sourceIndex = ensureIndex(for: source)
            blocks[sourceIndex / RowBlock.capacity].append(edgeId, to: sourceIndex % RowBlock.capacity)
            incomingBuckets[destination, default: []].updateOrAppend(edgeId)

            return Edge(id: edgeId)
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
            let edgeId = edge.id
            guard edgeId >= 0 && edgeId < edgeSources.count else { return nil }
            guard alive.contains(edgeId) else { return nil }
            let source = edgeSources[edgeId]
            let destination = edgeDestinations[edgeId]

            if let sourceIndex = vertexIndex[source] {
                blocks[sourceIndex / RowBlock.capacity].remove(edgeId, from: sourceIndex % RowBlock.capacity)
            }

            incomingBuckets[destination]?.remove(edgeId)
            alive.remove(edgeId)
            freeList.append(edgeId)
            return (source, destination)
        }
    }

    extension CSREdgeStorage: Sendable where Vertex: Sendable {}
    extension CSREdgeStorage.Edge: Sendable {}

#endif
