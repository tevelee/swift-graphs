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
        var vertexIndex: [Vertex: Int] = [:]
        @usableFromInline var freeRows: [Int] = []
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
        @usableFromInline var slots = EdgeSlots<Vertex>()
        @usableFromInline var alive: OrderedSet<Edge> = []
        @usableFromInline var incomingBuckets: [Vertex: OrderedSet<Edge>] = [:]

        @inlinable
        public var edgeCount: Int { alive.count }

        /// Returns a copy-on-write snapshot in insertion order.
        /// - Complexity: O(1) on average. A later mutation can copy the shared storage.
        @inlinable
        public func edges() -> OrderedSet<Edge> {
            alive
        }

        @inlinable
        public func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
            slots[edge.id]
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

        /// Returns a copy-on-write snapshot in insertion order.
        /// - Complexity: O(1) on average. A later mutation can copy the shared storage.
        @inlinable
        public func incomingEdges(of vertex: Vertex) -> OrderedSet<Edge> {
            incomingBuckets[vertex] ?? []
        }

        @inlinable
        public func inDegree(of vertex: Vertex) -> Int {
            incomingBuckets[vertex]?.count ?? 0
        }

        @inlinable
        mutating func ensureIndex(for vertex: Vertex) -> Int {
            if let existingIndex = vertexIndex[vertex] { return existingIndex }
            // Reuse a vacant row without moving other rows or changing their edge order.
            if let row = freeRows.popLast() {
                vertexIndex[vertex] = row
                return row
            }
            let newIndex = vertexIndex.count
            vertexIndex[vertex] = newIndex
            if newIndex % RowBlock.capacity == 0 { blocks.append(RowBlock()) }
            return newIndex
        }

        @inlinable
        public mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge {
            let edge = Edge(id: slots.insert(from: source, to: destination))
            alive.append(edge)

            let sourceIndex = ensureIndex(for: source)
            blocks[sourceIndex / RowBlock.capacity].append(edge.id, to: sourceIndex % RowBlock.capacity)
            incomingBuckets[destination, default: []].append(edge)

            return edge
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
            guard let previous = slots.remove(edge.id) else { return nil }
            if let index = vertexIndex[previous.source] {
                let block = index / RowBlock.capacity
                let row = index % RowBlock.capacity
                blocks[block].remove(edge.id, from: row)
                if blocks[block].edges(in: row).isEmpty {
                    vertexIndex.removeValue(forKey: previous.source)
                    freeRows.append(index)
                }
            }

            incomingBuckets[previous.destination, default: []].remove(edge)
            if incomingBuckets[previous.destination]?.isEmpty == true {
                incomingBuckets.removeValue(forKey: previous.destination)
            }
            alive.remove(edge)
            return previous
        }
    }

    extension CSREdgeStorage: Sendable where Vertex: Sendable {}
    extension CSREdgeStorage.Edge: Sendable {}

#endif
