extension EdgeStorage {
    /// Creates an ordered edge storage instance.
    @inlinable
    public static func ordered<Vertex>() -> OrderedEdgeStorage<Vertex> where Self == OrderedEdgeStorage<Vertex> {
        OrderedEdgeStorage()
    }
}

/// Insertion-ordered edges indexed by source and destination.
///
/// This is the edge storage of ``AdjacencyList``. Getting either incidence row
/// takes expected O(1) time. Iterating it takes time proportional to its degree.
public typealias IndexedOrderedEdgeStorage<Vertex: Hashable> = IndexedEdgeStorage<OrderedEdgeStorage<Vertex>>

extension IndexedEdgeStorage {
    /// Creates empty, insertion-ordered storage with both incidence indexes.
    @inlinable
    public init<V>() where Base == OrderedEdgeStorage<V> {
        self.init(base: .ordered())
    }
}

/// Insertion-ordered edges with O(1) endpoint lookup by descriptor. After *k* removals, a lookup takes O(log *k*) time.
///
/// Each incidence or degree query scans all live edges. Use
/// ``IndexedOrderedEdgeStorage`` for repeated queries by vertex.
public struct OrderedEdgeStorage<Vertex: Hashable>: EdgeStorage {
    /// An edge in the ordered edge storage.
    public struct Edge: Identifiable, Hashable {
        @usableFromInline
        let _id: Int
        public var id: some Hashable { _id }
        @usableFromInline
        init(_id: Int) { self._id = _id }
        @inlinable
        public func _rawHashValue(seed: Int) -> Int { descriptorHash(_id, seed: seed) }
    }

    @usableFromInline
    var _edges: [Edge] = []
    // The vertices that each edge joins, in the same order.
    @usableFromInline
    var _endpoints: [(source: Vertex, destination: Vertex)] = []
    @usableFromInline
    var _nextId: Int = 0

    /// The number of edges in storage.
    @inlinable
    public var edgeCount: Int {
        _edges.count
    }

    /// Returns all edges in storage.
    @inlinable
    public func edges() -> UniqueElements<Edge> {
        UniqueElements(serial: _edges)
    }

    /// Returns the endpoints of an edge.
    ///
    /// - Parameter edge: The edge to query
    /// - Returns: A tuple containing the source and destination vertices, or `nil` if the edge doesn't exist
    @inlinable
    public func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
        // Until an edge is removed, a descriptor's number is its position.
        if _endpoints.count == _nextId {
            return edge._id >= 0 && edge._id < _nextId ? _endpoints[edge._id] : nil
        }
        return _edges.serialPosition(of: edge).map { _endpoints[$0] }
    }

    /// Returns all outgoing edges from a vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A set of edges originating from the vertex
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> [Edge] {
        incidences { $0.source == vertex }
    }

    // Most endpoints do not match in a sparse graph. Check four at a time
    // to amortize loop overhead and read keys only for matching endpoints.
    @inlinable
    @inline(__always)
    internal func incidences(where matches: ((source: Vertex, destination: Vertex)) -> Bool) -> [Edge] {
        let values = _endpoints
        var result: [Edge] = []
        var i = 0
        while i <= values.count - 4 {
            var mask = matches(values[i]) ? 1 : 0
            if matches(values[i + 1]) { mask |= 2 }
            if matches(values[i + 2]) { mask |= 4 }
            if matches(values[i + 3]) { mask |= 8 }
            // Consume the lowest match first to preserve insertion order.
            while mask != 0 {
                result.append(_edges[i + mask.trailingZeroBitCount])
                mask &= mask - 1
            }
            i += 4
        }
        for j in i ..< values.count where matches(values[j]) {
            result.append(_edges[j])
        }
        return result
    }

    /// Returns the out-degree of a vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The number of outgoing edges from the vertex
    @inlinable
    public func outDegree(of vertex: Vertex) -> Int {
        var count = 0
        for edge in _endpoints where edge.source == vertex { count += 1 }
        return count
    }

    /// Returns all incoming edges to a vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A set of edges terminating at the vertex
    @inlinable
    public func incomingEdges(of vertex: Vertex) -> [Edge] {
        incidences { $0.destination == vertex }
    }

    /// Returns the in-degree of a vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The number of incoming edges to the vertex
    @inlinable
    public func inDegree(of vertex: Vertex) -> Int {
        var count = 0
        for edge in _endpoints where edge.destination == vertex { count += 1 }
        return count
    }

    /// Adds a new edge to storage.
    ///
    /// - Parameters:
    ///   - source: The source vertex of the edge
    ///   - destination: The destination vertex of the edge
    /// - Returns: The newly created edge
    @inlinable
    public mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge {
        let edge = Edge(_id: _nextId)
        _nextId &+= 1
        _edges.append(edge)
        _endpoints.append((source, destination))
        return edge
    }

    /// Inserts an edge without evicting any existing edges.
    @inlinable
    public mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge> {
        EdgeInsertion(edge: addEdge(from: source, to: destination))
    }

    /// Removes an edge from storage.
    ///
    /// - Parameter edge: The edge to remove
    @inlinable
    public mutating func remove(edge: Edge) {
        _ = removeEdgeWithEndpoints(edge)
    }

    /// Removes an edge and returns its former endpoints.
    ///
    /// - Complexity: O(E), because the edges after it move by one place.
    @inlinable
    public mutating func removeEdgeWithEndpoints(_ edge: Edge) -> (source: Vertex, destination: Vertex)? {
        guard let position = _edges.serialPosition(of: edge) else { return nil }
        _edges.remove(at: position)
        return _endpoints.remove(at: position)
    }

    /// Removes several edges in one pass, because each separate removal shifts the edges after it.
    ///
    /// - Complexity: O(E + *k* log *k*) for *k* input descriptors, including duplicates and absent edges.
    @inlinable
    public mutating func remove(edges: [Edge]) {
        let positions = _edges.serialPositions(of: edges)
        _edges.remove(atAscending: positions)
        _endpoints.remove(atAscending: positions)
    }

    /// Creates a new empty ordered edge storage.
    @inlinable
    public init() {}
}

extension OrderedEdgeStorage.Edge: SerialDescriptor {
    @inlinable var serialNumber: Int { _id }
}

extension OrderedEdgeStorage: Sendable where Vertex: Sendable {}
extension OrderedEdgeStorage.Edge: Sendable {}
