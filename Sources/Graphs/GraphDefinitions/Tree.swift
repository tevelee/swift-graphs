/// A graph whose underlying undirected graph contains no cycles.
///
/// Each connected component is a tree, possibly an isolated vertex. An empty
/// forest has no trees. A forest can expose both incidences of each undirected
/// edge or orient each edge once. Parallel links, reciprocal arcs and loops
/// would introduce cycles. The orientation need not designate any roots.
public protocol Forest<VertexDescriptor, EdgeDescriptor>: IncidenceGraph {}

extension Forest where Self: VertexListGraph & EdgeListGraph {
    /// The number of components, including isolated vertices.
    /// - Complexity: The cost of the vertex and logical edge counts.
    @inlinable
    public var treeCount: Int {
        GraphCancellation(Self.self).combinedCount(vertexCount, edgeCount, -)
    }
}

/// A nonempty, connected forest.
///
/// There is a unique simple path between any two vertices when direction
/// is ignored. A tree can have a designated root through ``RootedTree``.
/// Following a link in both directions requires suitable graph capabilities.
public protocol Tree<VertexDescriptor, EdgeDescriptor>: Forest {}

/// A forest with each component oriented away from its own root.
///
/// Every vertex has a finite chain of parents ending at a root. There may be
/// zero, one or many roots. A directed acyclic graph with a join is insufficient
/// because a vertex in a rooted forest has at most one incoming edge.
public protocol RootedForest<VertexDescriptor, EdgeDescriptor>: Forest, DirectedAcyclicGraph {}

extension RootedForest where Self: BidirectionalGraph & VertexListGraph {
    /// Visits the roots in vertex-list order, including every isolate.
    @inlinable
    public func roots() -> some Sequence<VertexDescriptor> {
        // An interrupted in-degree of zero does not establish a root.
        GraphCancellation(Self.self).elements(vertices().lazy.filter { inDegree(of: $0) == 0 })
    }
}

/// A nonempty rooted tree with every edge directed away from its root.
///
/// Each vertex is reachable from the root by a unique path. Enumerate children with
/// `children(of:)`. Trees that also conform to ``BidirectionalGraph`` provide
/// `parent(of:)` through their incoming edges.
/// Filtering can disconnect a tree. The filtered graph is a rooted forest.
public protocol RootedTree<VertexDescriptor, EdgeDescriptor>: Tree, RootedForest {
    /// The unique vertex with no incoming edge.
    var root: VertexDescriptor { get }
}

extension RootedForest {
    /// Returns the immediate children of a vertex in outgoing edge order.
    /// The sequence resolves each child as you iterate.
    @inlinable
    public func children(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        successors(of: vertex)
    }

    /// Returns whether a vertex has no children.
    /// The root of a single-vertex tree is a leaf. A root with one child is not.
    @inlinable
    public func isLeaf(_ vertex: VertexDescriptor) -> Bool {
        isSink(vertex: vertex)
    }
}

extension RootedForest where Self: BidirectionalGraph {
    /// Returns the parent of a vertex, or nil at the root.
    /// A cancellation-aware view returns nil if the lookup is interrupted.
    @inlinable
    public func parent(of vertex: VertexDescriptor) -> VertexDescriptor? {
        predecessorSource(of: parentEdge(of: vertex))
    }

    /// Returns the edge from the parent to this vertex, or nil at the root.
    @inlinable
    public func parentEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? {
        var incoming = incomingEdges(of: vertex).makeIterator()
        return incoming.next()
    }

    /// Visits the parent, grandparent and remaining ancestors up to the root.
    /// Each step reads one incoming row. The sequence is empty at the root.
    /// A cancellation-aware view yields only the steps completed before cancellation.
    @inlinable
    public func ancestors(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        sequence(state: vertex) { current in
            guard let next = parent(of: current) else { return nil }
            current = next
            return next
        }
    }
}
