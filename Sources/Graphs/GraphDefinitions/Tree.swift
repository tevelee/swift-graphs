/// A nonempty rooted tree with every edge directed away from its root.
///
/// Each vertex is reachable from the root by a unique path. Enumerate children with
/// `children(of:)`. Trees that also conform to ``BidirectionalGraph`` provide
/// `parent(of:)` through their incoming edges.
/// Filtering can disconnect a tree. The filtered graph remains acyclic.
public protocol Tree<VertexDescriptor, EdgeDescriptor>: DirectedAcyclicGraph {
    /// The unique vertex with no incoming edge.
    var root: VertexDescriptor { get }
}

extension Tree {
    /// Returns the immediate children of a vertex in outgoing edge order.
    /// The sequence resolves each child as you iterate.
    @inlinable
    public func children(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        successors(of: vertex)
    }

    /// Returns whether a vertex has no children.
    /// The root of a single-vertex tree is a leaf. A root with one child is not.
    /// On a bidirectional tree, `isLeaf(vertex:)` separately tests for degree one.
    @inlinable
    public func isLeaf(_ vertex: VertexDescriptor) -> Bool {
        isSink(vertex: vertex)
    }
}

extension Tree where Self: BidirectionalGraph {
    /// Returns the parent of a vertex, or nil at the root.
    public func parent(of vertex: VertexDescriptor) -> VertexDescriptor? {
        var incoming = incomingEdges(of: vertex).makeIterator()
        return incoming.next().flatMap(source)
    }
}
