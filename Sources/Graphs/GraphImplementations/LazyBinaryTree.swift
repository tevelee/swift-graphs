/// A rooted tree generated on demand from two independently optional children.
///
/// Supply stable positions. Every reachable vertex except the root must occur
/// exactly once as a child, and the root must never occur as a child. As with
/// ``LazyTree``, these guarantees are the caller's responsibility.
///
/// Construction never calls the provider. Each row or position query calls
/// it once. Use `indexed(throughDepth:)` to bound an infinite hierarchy.
public struct LazyBinaryTree<Vertex>: RootedTree, BinaryIncidenceGraph {
    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = SimpleEdge<Vertex>

    /// The one vertex with no parent.
    public let root: Vertex
    @usableFromInline let children: (Vertex) -> (left: Vertex?, right: Vertex?)

    /// Creates a tree with a provider for the left and right children.
    @inlinable
    public init(root: Vertex, children: @escaping (Vertex) -> (left: Vertex?, right: Vertex?)) {
        self.root = root
        self.children = children
    }

    /// Generates both child edges with one provider call.
    @inlinable
    public func binaryEdges(of vertex: Vertex) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        let pair = children(vertex)
        func edge(_ child: Vertex) -> EdgeDescriptor { .init(source: vertex, destination: child) }
        return (pair.left.map(edge), pair.right.map(edge))
    }

    /// The left edge, if occupied.
    @inlinable
    public func leftEdge(of vertex: Vertex) -> EdgeDescriptor? { binaryEdges(of: vertex).left }

    /// The right edge, if occupied.
    @inlinable
    public func rightEdge(of vertex: Vertex) -> EdgeDescriptor? { binaryEdges(of: vertex).right }

    /// Lists occupied positions from left to right.
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> [EdgeDescriptor] {
        let pair = binaryEdges(of: vertex)
        return [pair.left, pair.right].compactMap { $0 }
    }

    /// The parent endpoint.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> Vertex? { edge.source }

    /// The child endpoint.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> Vertex? { edge.destination }
}

/// Looks up an edge by generating the children of its source.
extension LazyBinaryTree: EdgeLookupGraph where Vertex: Equatable {}

extension LazyBinaryTree: AdjacencyGraph {
    /// Yields the occupied child positions from left to right.
    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> some Sequence<Vertex> {
        successors(of: vertex)
    }
}
