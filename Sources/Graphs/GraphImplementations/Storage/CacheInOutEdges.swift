import OrderedCollections

extension EdgeStorage {
    /// Creates a caching wrapper that provides O(1) access to incoming and outgoing edges.
    ///
    /// - Returns: A cached edge storage wrapper around this storage
    @inlinable
    public func cacheInOutEdges() -> CacheInOutEdges<Self> {
        CacheInOutEdges(base: self)
    }
}

/// An edge storage wrapper that caches incoming and outgoing edges for performance.
///
/// This wrapper maintains separate caches for incoming and outgoing edges to provide
/// O(1) access to edge lists, which is especially useful for algorithms that frequently
/// query the incidence structure of a graph.
public struct CacheInOutEdges<Base: EdgeStorage>: EdgeStorage {
    public typealias Vertex = Base.Vertex
    public typealias Edge = Base.Edge

    @usableFromInline
    var _base: Base

    /// The wrapped storage. Explicit edits rebuild the incidence caches.
    ///
    /// Mutating through this wrapper's edge operations updates caches incrementally.
    /// - Complexity: Reading is O(1); replacement or mutation rebuilds caches in O(E).
    public var base: Base {
        get { _base }
        set {
            _base = newValue
            rebuildCaches()
        }
        _modify {
            defer { rebuildCaches() }
            yield &_base
        }
    }

    /// Creates a new cached edge storage wrapper.
    ///
    /// - Parameter base: The underlying edge storage to wrap
    @inlinable
    public init(base: Base) {
        self._base = base
        rebuildCaches()
    }

    @inlinable
    mutating func rebuildCaches() {
        _outgoingEdges.removeAll(keepingCapacity: true)
        _incomingEdges.removeAll(keepingCapacity: true)
        // Hydrate caches for pre-populated storages
        for edge in _base.edges() {
            if let (source, destination) = _base.endpoints(of: edge) {
                _outgoingEdges[source, default: []].updateOrAppend(edge)
                _incomingEdges[destination, default: []].updateOrAppend(edge)
            }
        }
        if Base.self is any BinaryEdgeStorage.Type {
            // Update only values, without retaining a keys view that would copy the dictionary.
            var index = _outgoingEdges.startIndex
            while index != _outgoingEdges.endIndex {
                let source = _outgoingEdges.keys[index]
                _outgoingEdges.values[index] = OrderedSet(_base.outgoingEdges(of: source))
                _outgoingEdges.formIndex(after: &index)
            }
        }
    }

    // Edges within each bucket are ordered. Retiring a vertex need not shift other buckets.
    @usableFromInline
    var _outgoingEdges: [Vertex: OrderedSet<Edge>] = [:]
    @usableFromInline
    var _incomingEdges: [Vertex: OrderedSet<Edge>] = [:]

    /// Returns all outgoing edges from a vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A set of edges originating from the vertex
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> OrderedSet<Edge> {
        _outgoingEdges[vertex] ?? []
    }

    /// Returns the out-degree of a vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The number of outgoing edges from the vertex
    @inlinable
    public func outDegree(of vertex: Vertex) -> Int {
        outgoingEdges(of: vertex).count
    }

    /// Returns all incoming edges to a vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A set of edges terminating at the vertex
    @inlinable
    public func incomingEdges(of vertex: Vertex) -> OrderedSet<Edge> {
        _incomingEdges[vertex] ?? []
    }

    /// Returns the in-degree of a vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The number of incoming edges to the vertex
    @inlinable
    public func inDegree(of vertex: Vertex) -> Int {
        incomingEdges(of: vertex).count
    }

    /// Adds a new edge to storage.
    ///
    /// - Parameters:
    ///   - source: The source vertex of the edge
    ///   - destination: The destination vertex of the edge
    /// - Returns: The newly created edge
    @inlinable
    public mutating func addEdge(from source: Vertex, to destination: Vertex) -> Edge {
        addEdgeWithChanges(from: source, to: destination).edge
    }

    /// Inserts an edge while updating cached incidence for all insertion changes.
    @inlinable
    public mutating func addEdgeWithChanges(from source: Vertex, to destination: Vertex) -> EdgeInsertion<Vertex, Edge> {
        let insertion = _base.addEdgeWithChanges(from: source, to: destination)
        cache(insertion, from: source, to: destination)
        return insertion
    }

    @inlinable
    mutating func cache(_ insertion: EdgeInsertion<Vertex, Edge>, from source: Vertex, to destination: Vertex) {
        for removed in insertion.removedEdges {
            removeCachedEdge(removed.edge, from: removed.source, to: removed.destination)
        }
        // Inorder traversal requires left before right, even when the right edge was inserted first.
        if Base.self is any BinaryEdgeStorage.Type {
            _outgoingEdges[source] = OrderedSet(_base.outgoingEdges(of: source))
        } else {
            _outgoingEdges[source, default: []].updateOrAppend(insertion.edge)
        }
        _incomingEdges[destination, default: []].updateOrAppend(insertion.edge)
    }

    /// Removes an edge from storage.
    ///
    /// - Parameter edge: The edge to remove
    @inlinable
    public mutating func remove(edge: Edge) {
        _ = removeEdgeWithEndpoints(edge)
    }

    /// Removes an edge while updating cached incidence from its former endpoints.
    @inlinable
    public mutating func removeEdgeWithEndpoints(_ edge: Edge) -> (source: Vertex, destination: Vertex)? {
        guard let previous = _base.removeEdgeWithEndpoints(edge) else { return nil }
        removeCachedEdge(edge, from: previous.source, to: previous.destination)
        return previous
    }

    @inlinable
    mutating func removeCachedEdge(_ edge: Edge, from source: Vertex, to destination: Vertex) {
        // Live removed edges have both buckets. Defaulted subscripts preserve the
        // in-place OrderedSet mutation path instead of optional writeback copies.
        _outgoingEdges[source, default: []].remove(edge)
        _incomingEdges[destination, default: []].remove(edge)
    }

    /// Releases incidence buckets when an isolated vertex is retired.
    ///
    /// Edge removal keeps empty buckets for allocation-efficient reuse. Standalone
    /// storage callers can retire a vertex explicitly once its incident edges are gone.
    @inlinable
    public mutating func removeIsolatedVertex(_ vertex: Vertex) {
        _base.removeIsolatedVertex(vertex)
        _outgoingEdges.removeValue(forKey: vertex)
        _incomingEdges.removeValue(forKey: vertex)
    }

    /// Returns the endpoints of an edge.
    ///
    /// - Parameter edge: The edge to query
    /// - Returns: A tuple containing the source and destination vertices, or `nil` if the edge doesn't exist
    @inlinable
    public func endpoints(of edge: Edge) -> (source: Vertex, destination: Vertex)? {
        _base.endpoints(of: edge)
    }

    /// Returns all edges in storage.
    @inlinable
    public func edges() -> Base.Edges {
        _base.edges()
    }

    /// The number of edges in storage.
    @inlinable
    public var edgeCount: Int {
        _base.edgeCount
    }
}

extension CacheInOutEdges: Sendable where Base: Sendable, Base.Vertex: Sendable, Base.Edge: Sendable {}

extension CacheInOutEdges: BinaryEdgeStorage where Base: BinaryEdgeStorage {
    /// Forwards a positional write and updates both cached incidence directions.
    @inlinable
    public mutating func setChild(of parent: Vertex, at position: BinaryChildPosition, to child: Vertex) -> EdgeInsertion<Vertex, Edge>? {
        guard let insertion = _base.setChild(of: parent, at: position, to: child) else { return nil }
        cache(insertion, from: parent, to: child)
        return insertion
    }

    /// Returns the wrapped binary storage's left child edge.
    @inlinable
    public func leftEdge(of vertex: Vertex) -> Edge? { _base.leftEdge(of: vertex) }

    /// Returns the wrapped binary storage's right child edge.
    @inlinable
    public func rightEdge(of vertex: Vertex) -> Edge? { _base.rightEdge(of: vertex) }
}
