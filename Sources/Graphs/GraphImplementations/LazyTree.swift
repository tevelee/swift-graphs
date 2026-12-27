/// A rooted tree that generates the children of each vertex on demand.
///
/// Supply a stable, finite collection of immediate children for each vertex.
/// Each reachable vertex other than the root must occur as a child exactly
/// once, and the root must never occur as a child. These conditions are
/// the caller's responsibility. The tree can have unbounded depth.
///
/// Construction does not evaluate the provider. Each outgoing row or degree
/// request evaluates it again. Bound searches on infinite trees.
public struct LazyTree<Vertex, Children: Collection<Vertex>>: RootedTree {
    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = SimpleEdge<Vertex>
    public typealias OutgoingEdges = LazyMapCollection<Children, EdgeDescriptor>

    /// The vertex from which all others are reachable.
    public let root: Vertex
    @usableFromInline let graph: LazyIncidenceGraph<Vertex, EdgeDescriptor, OutgoingEdges>

    /// Creates a tree from a root and a function returning its immediate descendants.
    @inlinable
    public init(root: Vertex, children: @escaping (Vertex) -> Children) {
        self.root = root
        graph = LazyIncidenceGraph(neighbors: children)
    }

    /// Generates edges in the order supplied by the child provider.
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> OutgoingEdges { graph.outgoingEdges(of: vertex) }

    /// Returns the number of children of the vertex.
    @inlinable
    public func outDegree(of vertex: Vertex) -> Int { graph.outDegree(of: vertex) }

    /// Returns the parent endpoint of the edge.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> Vertex? { graph.source(of: edge) }

    /// Returns the child endpoint of the edge.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> Vertex? { graph.destination(of: edge) }
}

/// Looks up an edge by generating the children of its source.
extension LazyTree: EdgeLookupGraph where Vertex: Equatable {}

extension LazyTree: AdjacencyGraph {
    /// Yields children in provider order as they are requested.
    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> some Sequence<Vertex> {
        graph.adjacentVertices(of: vertex)
    }
}
