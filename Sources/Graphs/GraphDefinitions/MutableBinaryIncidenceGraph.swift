/// A binary graph with independently addressable child positions.
///
/// A setter returns the edge installed in the requested position. Returning
/// `nil` must leave the graph unchanged, including edge descriptors and properties.
///
/// The defaults only fill vacant positions. They require left-first insertion
/// and an `addEdge(from:to:)` that leaves the graph unchanged on failure.
/// Implement the setters directly to support replacement, a right child alone,
/// or a different insertion policy.
public protocol MutableBinaryIncidenceGraph<VertexDescriptor, EdgeDescriptor>: BinaryIncidenceGraph, MutableGraph {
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
    /// Fills a vacant left position. An occupied position returns `nil`.
    @discardableResult
    @inlinable
    public mutating func setLeftNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor? {
        guard leftEdge(of: parent) == nil else { return nil }
        return addEdge(from: parent, to: child)
    }

    /// Fills a vacant right position when the left position is occupied.
    @discardableResult
    @inlinable
    public mutating func setRightNeighbor(of parent: VertexDescriptor, to child: VertexDescriptor) -> EdgeDescriptor? {
        guard leftEdge(of: parent) != nil, rightEdge(of: parent) == nil else { return nil }
        return addEdge(from: parent, to: child)
    }
}
