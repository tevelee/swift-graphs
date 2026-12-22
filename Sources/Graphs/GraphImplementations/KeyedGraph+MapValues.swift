import OrderedCollections

extension KeyedGraph {
    /// Returns a graph with the same vertices and edges, and a new value on each edge.
    ///
    /// ```swift
    /// let hours = roads.mapEdgeValues { Double($0) / 100 }
    /// ```
    ///
    /// Edge descriptors stay the same, so a path found in one graph can be read in the other.
    ///
    /// - Parameter transform: Returns the new value for an old one. It runs once per edge, in no particular order.
    /// - Returns: A graph with the same structure and vertex values.
    /// - Complexity: O(V + E).
    @inlinable
    public func mapEdgeValues<NewValue>(_ transform: (EdgeValue) throws -> NewValue) rethrows -> KeyedGraph<Key, VertexValue, NewValue> {
        try replacing(edgeValues: edgeValues.mapValues(transform)) { $0 }
    }

    /// Returns a graph with the same vertices and edges, and a new value on each vertex.
    ///
    /// ```swift
    /// let versions = modules.mapVertexValues(\.version)
    /// ```
    ///
    /// Edge descriptors stay the same, so a path found in one graph can be read in the other.
    ///
    /// - Parameter transform: Returns the new value for an old one. It runs once per vertex, in vertex order.
    /// - Returns: A graph with the same structure and edge values.
    /// - Complexity: O(V + E).
    @inlinable
    public func mapVertexValues<NewValue>(_ transform: (VertexValue) throws -> NewValue) rethrows -> KeyedGraph<Key, NewValue, EdgeValue> {
        try replacing(edgeValues: edgeValues, transform)
    }

    @inlinable
    func replacing<NewVertexValue, NewEdgeValue>(
        edgeValues: [KeyedEdge<Key>: NewEdgeValue],
        _ transform: (VertexValue) throws -> NewVertexValue
    ) rethrows -> KeyedGraph<Key, NewVertexValue, NewEdgeValue> {
        var result = KeyedGraph<Key, NewVertexValue, NewEdgeValue>()
        result.storage = try storage.mapValues { vertex in
            var copy = KeyedGraph<Key, NewVertexValue, NewEdgeValue>.Vertex(value: try transform(vertex.value))
            copy.outgoing = vertex.outgoing
            copy.incoming = vertex.incoming
            return copy
        }
        result.edgeValues = edgeValues
        // Edges added to the new graph must not reuse the identity of a removed one.
        result.nextEdgeID = nextEdgeID
        return result
    }
}
