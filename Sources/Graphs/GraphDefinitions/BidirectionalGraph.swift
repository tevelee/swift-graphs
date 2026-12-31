/// A protocol for graphs that provide access to both incoming and outgoing edges.
///
/// A bidirectional graph extends the incidence graph concept to support traversal
/// in both directions - from vertices to their successors (outgoing edges) and
/// from vertices to their predecessors (incoming edges). This is essential for
/// many graph algorithms that need to traverse edges in both directions.
public protocol BidirectionalGraph<VertexDescriptor, EdgeDescriptor>: IncidenceGraph {
    /// The type of sequence returned when querying incoming edges.
    associatedtype IncomingEdges: Sequence<EdgeDescriptor>

    /// Returns all incoming edges to the specified vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A sequence of edge descriptors representing incoming edges
    func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges

    /// Returns the number of incoming edges to the specified vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The in-degree of the vertex
    func inDegree(of vertex: VertexDescriptor) -> Int

    /// Counts incidences at this vertex. A directed graph adds incoming and outgoing
    /// degrees. A symmetric undirected graph already includes both ends in its outgoing
    /// incidences, so each non-loop contributes one and each loop contributes two.
    /// Use `inDegree(of:)` plus `outDegree(of:)` explicitly to count both directions.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The total degree of the vertex
    func degree(of vertex: VertexDescriptor) -> Int
}

extension BidirectionalGraph where IncomingEdges: Collection {
    /// Counts the incoming incidences using the collection's `count`.
    /// - Complexity: The cost of obtaining the collection plus O(1) for
    ///   random-access collections or O(n) for other collections.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { incomingEdges(of: vertex).count }
}

extension BidirectionalGraph {
    /// Returns all predecessor vertices of the specified vertex.
    ///
    /// This is a convenience method that extracts the source vertices from
    /// all incoming edges of the given vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A lazy sequence of predecessor vertices
    @inlinable
    public func predecessors(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        IncidenceVertices(in: self, row: incomingEdges(of: vertex), endpoint: source)
    }

    /// Counts incidences at this vertex. A directed graph adds incoming and outgoing
    /// degrees. A symmetric undirected graph already includes both ends in its outgoing
    /// incidences, so each non-loop contributes one and each loop contributes two.
    /// Use `inDegree(of:)` plus `outDegree(of:)` explicitly to count both directions.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The total degree of the vertex
    @inlinable
    public func degree(of vertex: VertexDescriptor) -> Int {
        degree(of: vertex, cancellation: GraphCancellation(Self.self))
    }

    @inlinable
    func degree(of vertex: VertexDescriptor, cancellation: GraphCancellation) -> Int {
        guard !cancellation.hasRunOut else { return 0 }
        // An indexed filter can retain the rows visited by its symmetry check.
        // Without vertex keys, capture the local count before that check.
        if !(VertexDescriptor.self is any Hashable.Type), let count = unindexedDegree(at: vertex, cancellation: cancellation) {
            return cancellation.hasRunOut ? 0 : count
        }
        return degree(of: vertex, isUndirected: isUndirected, cancellation: cancellation)
    }

    /// Let a bulk operation check the symmetry of a filtered graph once for all vertices.
    @inlinable
    func degree(of vertex: VertexDescriptor, isUndirected: Bool, cancellation: GraphCancellation) -> Int {
        cancellation.combinedCount(isUndirected ? 0 : inDegree(of: vertex), outDegree(of: vertex), +)
    }

    /// Determines whether the specified vertex is isolated (has no edges).
    ///
    /// On a filtered undirected row, either direction of a road establishes
    /// a neighbor. The filter can stop at the first such road.
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: `true` if the vertex has no edges, `false` otherwise
    @inlinable
    public func isIsolated(vertex: VertexDescriptor) -> Bool {
        // Zero incidences in both directions works even for a split undirected
        // view. Computing total degree can check symmetry across the entire graph.
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return false }
        if Self.self is any ReversibleIncidenceRows.Type { return isSink(vertex: vertex) }
        if let isolated = pairedIsolation(at: vertex, checking: cancellation) { return isolated }
        if let read = localRows(at: vertex) {
            return read(false, cancellation).isEmpty && !cancellation.hasRunOut
                && read(true, cancellation).isEmpty && !cancellation.hasRunOut
        }
        return isSink(vertex: vertex) && isSource(vertex: vertex)
    }

    /// Determines whether the specified vertex is a source (has no incoming edges).
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: `true` if the vertex has no incoming edges, `false` otherwise
    @inlinable
    public func isSource(vertex: VertexDescriptor) -> Bool {
        rowIsEmpty(incomingEdges(of: vertex), degree: inDegree(of: vertex))
    }

    // Prefer the rooted forest predicate when passing tree.isLeaf to filter.
    /// Determines whether the specified vertex is a leaf.
    ///
    /// In a ``RootedForest``, which includes every rooted tree, a leaf is a vertex without children. The answer is the
    /// same as that of ``RootedForest/isLeaf(_:)``. Other graphs have no root to tell a parent from a child, so a leaf
    /// is a vertex with exactly one edge, in either direction.
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: `true` if the vertex is a leaf, `false` otherwise
    @_disfavoredOverload
    @inlinable
    public func isLeaf(vertex: VertexDescriptor) -> Bool {
        self is any RootedForest ? isSink(vertex: vertex) : degree(of: vertex) == 1
    }
}
