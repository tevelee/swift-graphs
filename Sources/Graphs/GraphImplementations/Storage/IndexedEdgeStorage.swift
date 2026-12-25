import OrderedCollections

/// Indexes each vertex's incoming and outgoing edges in the wrapped store.
///
/// Looking up a row takes expected O(1) time. Iterating either direction
/// takes time proportional to its degree. Removing an edge preserves the
/// order of the surviving edges in each row.
public struct IndexedEdgeStorage<Base: EdgeStorage>: EdgeStorage {
    /// The type of the endpoints.
    public typealias Vertex = Base.Vertex
    /// The type that identifies an edge.
    public typealias Edge = Base.Edge

    // Only the edges within a row have observable order. Retiring a vertex
    // can discard both directions without shifting other vertices' rows.
    @usableFromInline
    struct Row {
        @usableFromInline var outgoing: OrderedSet<Edge> = []
        @usableFromInline var incoming: OrderedSet<Edge> = []

        @inlinable init() {}
    }

    @usableFromInline
    var rows: [Vertex: Row] = [:]
    @usableFromInline
    var _base: Base

    // Replacing the base cannot change its type. Resolve the ordering rule
    // once instead of testing protocol conformance on every insertion.
    @usableFromInline
    let usesBinaryOrder = Base.self is any BinaryEdgeStorage.Type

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
        rows.removeAll(keepingCapacity: true)
        // Hydrate caches for pre-populated storages
        for edge in _base.edges() {
            if let (source, destination) = _base.endpoints(of: edge) {
                if usesBinaryOrder {
                    // A parent may have connected its right child first. Read both slots once.
                    if rows[source]?.outgoing.isEmpty ?? true {
                        rows[source, default: Row()].outgoing = binaryRow(of: source)
                    }
                } else {
                    rows[source, default: Row()].outgoing.updateOrAppend(edge)
                }
                rows[destination, default: Row()].incoming.updateOrAppend(edge)
            }
        }
    }

    /// The left edge, then the right one.
    @inlinable
    func binaryRow(of parent: Vertex) -> OrderedSet<Edge> {
        // The two are distinct, so the set can take over the base's array.
        OrderedSet(uncheckedUniqueElements: _base.outgoingEdges(of: parent))
    }

    /// Returns all outgoing edges from a vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A set of edges originating from the vertex
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> UniqueElements<Edge> {
        UniqueElements(rows[vertex]?.outgoing ?? [])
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
    public func incomingEdges(of vertex: Vertex) -> UniqueElements<Edge> {
        UniqueElements(rows[vertex]?.incoming ?? [])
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
        if usesBinaryOrder {
            rows[source, default: Row()].outgoing = binaryRow(of: source)
        } else {
            rows[source, default: Row()].outgoing.updateOrAppend(insertion.edge)
        }
        rows[destination, default: Row()].incoming.updateOrAppend(insertion.edge)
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

    /// Removes several edges, and reads each affected row once.
    @inlinable
    public mutating func remove(edges: [Edge]) {
        var sources: Set<Vertex> = []
        var destinations: Set<Vertex> = []
        for edge in edges {
            guard let (source, destination) = _base.endpoints(of: edge) else { continue }
            sources.insert(source)
            destinations.insert(destination)
        }
        _base.remove(edges: edges)
        let removed = Set(edges)
        for source in sources { rows[source, default: Row()].outgoing.removeAll(where: removed.contains) }
        for destination in destinations { rows[destination, default: Row()].incoming.removeAll(where: removed.contains) }
    }

    @inlinable
    mutating func removeCachedEdge(_ edge: Edge, from source: Vertex, to destination: Vertex) {
        // Live removed edges have both buckets. Defaulted subscripts preserve the
        // in-place OrderedSet mutation path instead of optional writeback copies.
        rows[source, default: Row()].outgoing.remove(edge)
        rows[destination, default: Row()].incoming.remove(edge)
    }

    /// Releases incidence buckets when an isolated vertex is retired.
    ///
    /// Edge removal keeps empty buckets for allocation-efficient reuse. Standalone
    /// storage callers can retire a vertex explicitly once its incident edges are gone.
    @inlinable
    public mutating func removeIsolatedVertex(_ vertex: Vertex) {
        _base.removeIsolatedVertex(vertex)
        rows.removeValue(forKey: vertex)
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

extension IndexedEdgeStorage.Row: Sendable where Base.Edge: Sendable {}
extension IndexedEdgeStorage: Sendable where Base: Sendable, Base.Vertex: Sendable, Base.Edge: Sendable {}

extension IndexedEdgeStorage: BinaryEdgeStorage where Base: BinaryEdgeStorage {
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
