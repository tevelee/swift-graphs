/// A finite directed graph that supplies a complete topological order.
///
/// The order contains each listed vertex exactly once, including isolates. Every edge
/// points from an earlier vertex to a later one. The order can differ from `vertices()`.
/// Keep the topology and any view predicates stable while consuming the order.
public protocol DirectedAcyclicGraph<VertexDescriptor, EdgeDescriptor>: IncidenceGraph, VertexListGraph {
    /// A reusable sequence that supports both forward and backward passes.
    associatedtype TopologicalOrder: BidirectionalCollection<VertexDescriptor>

    /// A valid order available without performing another topological sort.
    var topologicalOrder: TopologicalOrder { get }
}

/// A nonempty rooted tree with every edge directed away from its root.
///
/// Each non-root vertex has exactly one incoming edge. Following incoming edges
/// always reaches the root. A preorder traversal supplies a topological order.
/// Filtering can disconnect a tree, so the resulting view promises only an order.
public protocol Tree<VertexDescriptor, EdgeDescriptor>: DirectedAcyclicGraph, BidirectionalGraph {
    /// The unique vertex with no incoming edge.
    var root: VertexDescriptor { get }
}

extension Tree {
    /// Returns the parent of a listed vertex, or nil at the root.
    public func parent(of vertex: VertexDescriptor) -> VertexDescriptor? {
        var incoming = incomingEdges(of: vertex).makeIterator()
        return incoming.next().flatMap(source)
    }
}
