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

            /// Creates a descriptor for the edge with this number. Use the descriptors that the storage returns instead.
            @inlinable
            public init(id: Int) {
                self.id = id
            }

            @inlinable
            public func _rawHashValue(seed: Int) -> Int { descriptorHash(id, seed: seed) }
        }

        /// The edges leaving one vertex, in insertion order.
        ///
        /// A row reads the stored descriptors in place, so listing a vertex's edges copies nothing.
        /// It keeps its contents if the graph changes later.
        public struct Row {
            @usableFromInline let edges: ArraySlice<Edge>

            @inlinable
            init(_ edges: ArraySlice<Edge>) {
                self.edges = edges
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
            @usableFromInline var descriptors: [Edge] = []

            @inlinable init() {}

            @inlinable func edges(in row: Int) -> ArraySlice<Edge> {
                descriptors[offsets[row] ..< offsets[row + 1]]
            }

            @inlinable mutating func append(_ id: Int, to row: Int) {
                descriptors.insert(Edge(id: id), at: offsets[row + 1])
                for i in (row + 1) ..< offsets.count { offsets[i] += 1 }
            }

            @inlinable mutating func remove(_ id: Int, from row: Int) {
                guard let position = edges(in: row).firstIndex(of: Edge(id: id)) else { return }
                descriptors.remove(at: position)
                for i in (row + 1) ..< offsets.count { offsets[i] -= 1 }
            }
        }

        @usableFromInline var blocks: [RowBlock] = []
        @usableFromInline var slots = EdgeSlots<Vertex>()
        @usableFromInline var alive: OrderedSet<Edge> = []
        @usableFromInline var incomingBuckets: [Vertex: OrderedSet<Edge>] = [:]

        /// The number of live edges.
        @inlinable
        public var edgeCount: Int { alive.count }

        /// Returns a copy-on-write snapshot in insertion order.
        /// - Complexity: O(1) on average. A later mutation can copy the shared storage.
        @inlinable
        public func edges() -> UniqueElements<Edge> {
            UniqueElements(alive)
        }

        /// The vertices that the edge joins, or `nil` if no live edge has this descriptor.
        @inlinable
        public func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
            slots[edge.id]
        }

        @inlinable
        func outgoingRow(of vertex: Vertex) -> ArraySlice<Edge> {
            guard let index = vertexIndex[vertex] else { return [] }
            return blocks[index / RowBlock.capacity].edges(in: index % RowBlock.capacity)
        }

        /// The edges leaving a vertex, in insertion order.
        @inlinable
        public func outgoingEdges(of vertex: Vertex) -> Row {
            Row(outgoingRow(of: vertex))
        }

        /// The number of edges leaving a vertex.
        @inlinable
        public func outDegree(of vertex: Vertex) -> Int {
            outgoingRow(of: vertex).count
        }

        /// Returns a copy-on-write snapshot in insertion order.
        /// - Complexity: O(1) on average. A later mutation can copy the shared storage.
        @inlinable
        public func incomingEdges(of vertex: Vertex) -> UniqueElements<Edge> {
            UniqueElements(incomingBuckets[vertex] ?? [])
        }

        /// The number of edges entering a vertex.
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

        /// Appends an edge to the row of its source. It can receive the descriptor of an edge that was removed.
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

        /// Removes an edge. Nothing changes if no live edge has this descriptor.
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

    extension CSREdgeStorage.Row: RandomAccessCollection {
        @inlinable public var startIndex: Int { 0 }
        @inlinable public var endIndex: Int { edges.count }
        @inlinable public subscript(position: Int) -> CSREdgeStorage.Edge { edges[edges.startIndex + position] }

        @inlinable
        public func makeIterator() -> IndexingIterator<ArraySlice<CSREdgeStorage.Edge>> {
            edges.makeIterator()
        }

        @inlinable
        public func withContiguousStorageIfAvailable<Result>(
            _ body: (UnsafeBufferPointer<CSREdgeStorage.Edge>) throws -> Result
        ) rethrows -> Result? {
            try edges.withContiguousStorageIfAvailable(body)
        }
    }

    extension CSREdgeStorage.Row: ExpressibleByArrayLiteral {
        @inlinable
        public init(arrayLiteral elements: CSREdgeStorage.Edge...) {
            self.init(elements[...])
        }
    }

    extension CSREdgeStorage.Row: Hashable {}
    extension CSREdgeStorage.Row: Sendable where Vertex: Sendable {}
    extension CSREdgeStorage: Sendable where Vertex: Sendable {}
    extension CSREdgeStorage.Edge: Sendable {}

    // A traversal can read the stored descriptors in insertion order without
    // the wrapper returned by the public storage API.
    @usableFromInline
    protocol ContiguousOutgoingRows: IncidenceGraph {
        func outgoingRow(of vertex: VertexDescriptor) -> ArraySlice<EdgeDescriptor>
    }

    extension StorageBackedAdjacencyList: ContiguousOutgoingRows where EdgeStore == CSREdgeStorage<VertexStore.Vertex> {
        @inlinable
        func outgoingRow(of vertex: VertexDescriptor) -> ArraySlice<EdgeDescriptor> {
            edgeStorage.outgoingRow(of: vertex)
        }
    }

    extension IncidenceGraph {
        // Open the storage capability once per search, outside the vertex loop.
        @inlinable
        func contiguousOutgoingRows() -> ((VertexDescriptor) -> ArraySlice<EdgeDescriptor>)? {
            // Array rows already expose contiguous storage. Let specialization
            // discard the alternative traversal before opening the capability.
            if OutgoingEdges.self == [EdgeDescriptor].self { return nil }
            guard Self.self is any ContiguousOutgoingRows.Type, let rows = self as? any ContiguousOutgoingRows else { return nil }
            func open<G: ContiguousOutgoingRows>(_ graph: G) -> ((VertexDescriptor) -> ArraySlice<EdgeDescriptor>)? {
                graph.outgoingRow(of:) as? (VertexDescriptor) -> ArraySlice<EdgeDescriptor>
            }
            return open(rows)
        }
    }
#endif
