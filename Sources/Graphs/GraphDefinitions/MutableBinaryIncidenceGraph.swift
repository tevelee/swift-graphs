/// A protocol for mutable graphs that represent binary trees.
///
/// Mutable binary incidence graphs extend binary incidence graphs with the ability
/// to modify the tree structure by setting left and right neighbors of vertices.
/// This is useful for building and modifying binary tree structures.
public protocol MutableBinaryIncidenceGraph: BinaryIncidenceGraph, MutableGraph {
    /// Sets the left neighbor of a parent vertex to a child vertex.
    ///
    /// - Parameters:
    ///   - parent: The parent vertex
    ///   - child: The child vertex to set as the left neighbor
    /// - Returns: The edge descriptor of the created edge, or `nil` if the operation failed
    @discardableResult
    @inlinable
    mutating func setLeftNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor?

    /// Sets the right neighbor of a parent vertex to a child vertex.
    ///
    /// - Parameters:
    ///   - parent: The parent vertex
    ///   - child: The child vertex to set as the right neighbor
    /// - Returns: The edge descriptor of the created edge, or `nil` if the operation failed
    @discardableResult
    @inlinable
    mutating func setRightNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor?
}

extension MutableBinaryIncidenceGraph {
    /// Replaces the left child using ordinary insertion. This default assumes
    /// insertion fills an empty left position first.
    @discardableResult
    @inlinable
    public mutating func setLeftNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor? {
        if let existing = leftEdge(of: parent) { remove(edge: existing) }
        return addEdge(from: parent, to: child)
    }

    /// Replaces the right child using left-first insertion. With no left child,
    /// returns nil without removing an existing right child. Override this method
    /// to support a right child alone or a different insertion order.
    @discardableResult
    @inlinable
    public mutating func setRightNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor? {
        guard leftEdge(of: parent) != nil else { return nil }
        if let existing = rightEdge(of: parent) { remove(edge: existing) }
        return addEdge(from: parent, to: child)
    }
}
