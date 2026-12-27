/// A rooted tree whose outgoing edges have independent left and right positions.
public typealias BinaryTree = RootedTree & BinaryIncidenceGraph

/// A rooted forest with left and right positions in every component.
public typealias BinaryForest = RootedForest & BinaryIncidenceGraph

/// A graph with at most one outgoing edge in each of two positions.
///
/// The occupied positions account for the entire outgoing row, in either
/// iteration order. A right edge can exist on its own. Vertices can have
/// multiple parents or participate in cycles unless a stronger guarantee
/// such as ``RootedForest`` applies.
public protocol BinaryIncidenceGraph<VertexDescriptor, EdgeDescriptor>: IncidenceGraph {
    /// Returns the left edge from the specified vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The left edge descriptor, or `nil` if no left edge exists
    @inlinable
    func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor?

    /// Returns the right edge from the specified vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The right edge descriptor, or `nil` if no right edge exists
    @inlinable
    func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor?

    /// Reads both positions together. A lazy graph can generate the pair once.
    func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?)
}

extension BinaryIncidenceGraph {
    /// Reads the two independently optional positions.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        (leftEdge(of: vertex), rightEdge(of: vertex))
    }

    // Reading the position and resolving its destination can each invoke client code.
    @inlinable
    func binaryNeighbor(along position: @autoclosure () -> EdgeDescriptor?) -> VertexDescriptor? {
        guard !hasRunOut, let edge = position() else { return nil }
        return indexedValue(destination(of: edge), or: nil)
    }

    /// The left child of a vertex, or `nil` if that position is empty.
    /// A cancellation-aware view also returns `nil` for an interrupted lookup.
    @inlinable
    public func leftNeighbor(of v: VertexDescriptor) -> VertexDescriptor? {
        binaryNeighbor(along: leftEdge(of: v))
    }

    /// The right child of a vertex, or `nil` if that position is empty.
    /// A cancellation-aware view also returns `nil` for an interrupted lookup.
    @inlinable
    public func rightNeighbor(of v: VertexDescriptor) -> VertexDescriptor? {
        binaryNeighbor(along: rightEdge(of: v))
    }
}
