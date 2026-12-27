extension RootedForest where Self: BinaryIncidenceGraph {
    /// Swaps left and right throughout the hierarchy without copying any edges.
    @inlinable
    public func mirrored() -> MirroredBinaryForest<Self> { .init(base: self) }
}

/// A read-only binary forest with the original descriptors and opposite positions.
///
/// Outgoing rows visit the new left edge first. The vertex list, edge list
/// and topological order, when available, retain the base's order.
/// Mirroring changes child positions and preserves any declared bipartition.
public struct MirroredBinaryForest<Base: BinaryForest>: RootedForest, BinaryIncidenceGraph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The original hierarchy.
    public let base: Base

    @inlinable
    init(base: Base) { self.base = base }

    /// Restores the original hierarchy and its outgoing order.
    @inlinable
    public func mirrored() -> Base { base }

    /// The original right edge.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.rightEdge(of: vertex) }

    /// The original left edge.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.leftEdge(of: vertex) }

    /// Exchanges the two positions, including any vacancy.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        let pair = base.binaryEdges(of: vertex)
        return (pair.right, pair.left)
    }

    /// Lists the original right edge before the original left edge.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        let pair = binaryEdges(of: vertex)
        return [pair.left, pair.right].compactMap { $0 }
    }

    /// The original number of children.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }

    /// The original parent endpoint.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }

    /// The original child endpoint.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }
}

extension MirroredBinaryForest: Tree, RootedTree where Base: RootedTree {
    /// The unchanged root.
    @inlinable
    public var root: VertexDescriptor { base.root }
}

extension MirroredBinaryForest: VertexListGraph where Base: VertexListGraph {
    /// The base vertex list.
    @inlinable
    public func vertices() -> Base.Vertices { base.vertices() }
    /// The number of vertices.
    @inlinable
    public var vertexCount: Int { base.vertexCount }
}

extension MirroredBinaryForest: EdgeListGraph where Base: EdgeListGraph {
    /// The base edge list.
    @inlinable
    public func edges() -> Base.Edges { base.edges() }
    /// The number of edges.
    @inlinable
    public var edgeCount: Int { base.edgeCount }
}

extension MirroredBinaryForest: BidirectionalGraph where Base: BidirectionalGraph {
    /// The unchanged incoming row.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> Base.IncomingEdges { base.incomingEdges(of: vertex) }
    /// The number of parent edges.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { base.inDegree(of: vertex) }
}

extension MirroredBinaryForest: BipartiteGraph where Base: BipartiteGraph {
    /// Returns the original left partition in its declared order.
    @inlinable
    public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }

    /// Returns the original right partition in its declared order.
    @inlinable
    public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }

    /// Returns the original side of the vertex, or nil if it is absent.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

extension MirroredBinaryForest: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The original parent-before-child order.
    @inlinable
    public var topologicalOrder: Base.TopologicalOrder { base.topologicalOrder }
}

extension MirroredBinaryForest: EdgeLookupGraph where VertexDescriptor: Equatable {
    /// Returns the first matching outgoing edge while the query is active.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        firstEdgeInView(from: source, to: destination)
    }
}
extension MirroredBinaryForest: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}
extension MirroredBinaryForest: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}
extension MirroredBinaryForest: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension MirroredBinaryForest: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}
extension MirroredBinaryForest: Sendable where Base: Sendable {}
extension MirroredBinaryForest: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
