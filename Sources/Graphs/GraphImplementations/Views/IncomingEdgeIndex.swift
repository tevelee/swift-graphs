/// A bidirectional view that stores incoming incidences and reads outgoing rows from its base.
///
/// Build this with `indexingIncomingEdges()`. Keep the topology, descriptors and view
/// predicates stable while using the index. Rebuild after a change.
public struct IncomingEdgeIndex<Base: IncidenceGraph & VertexListGraph>: BidirectionalGraph, VertexListGraph
where Base.VertexDescriptor: Hashable {
    /// An original vertex descriptor.
    public typealias VertexDescriptor = Base.VertexDescriptor
    /// An original edge descriptor, including its orientation.
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The graph supplying outgoing edges, endpoints and properties.
    public let base: Base
    @usableFromInline let incoming: [VertexDescriptor: [EdgeDescriptor]]

    @inlinable
    init(base: Base, incoming: [VertexDescriptor: [EdgeDescriptor]]) {
        self.base = base
        self.incoming = incoming
    }

    /// Lists vertices in the original order, including isolates.
    @inlinable
    public func vertices() -> Base.Vertices { base.vertices() }
    /// The original number of vertices.
    @inlinable public var vertexCount: Int { base.vertexCount }
    /// Reads the base's outgoing row on demand.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> Base.OutgoingEdges { base.outgoingEdges(of: vertex) }
    /// Returns the original out-degree.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }
    /// Returns the original source.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
    /// Returns the original destination.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }

    /// Returns the stored row in scan order, or an empty array for an absent vertex. Expected O(1).
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        indexedValue(incoming[vertex] ?? [], or: [])
    }

}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Adds incoming rows by scanning each distinct vertex's outgoing edges once, in first appearance order.
    ///
    /// Preserves loops and parallel incidences. Edges without a destination are skipped.
    /// The index reads outgoing edges from the base. For single-pass rows, use
    /// `memoized().indexingIncomingEdges()` so later searches can read them again.
    /// Use `indexingIncomingEdges().reversed()` to search toward a fixed destination.
    /// - Complexity: Expected O(V + E) time for linear enumeration.
    ///   Construction uses O(V + E) extra space. The finished index stores O(E) incidences.
    @inlinable
    public func indexingIncomingEdges() -> IncomingEdgeIndex<Self> {
        var scanned: Set<VertexDescriptor> = []
        return indexingIncomingEdges(from: vertices()) { scanned.insert($0).inserted }
    }

    // Callers with an existing vertex index can skip both a second listing and deduplication.
    @inlinable
    func indexingIncomingEdges(
        from listing: @autoclosure () -> some Sequence<VertexDescriptor>,
        scanning shouldScan: (VertexDescriptor) -> Bool = { _ in true }
    ) -> IncomingEdgeIndex<Self> {
        var incoming: [VertexDescriptor: [EdgeDescriptor]] = [:]
        let cancellation = GraphCancellation(Self.self)
        cancellation.forEach(listing()) { vertex in
            guard shouldScan(vertex) else { return }
            forEachDestination(from: vertex, cancellation: cancellation) { edge, destination in
                incoming[destination, default: []].append(edge)
            }
        }
        return IncomingEdgeIndex(base: self, incoming: cancellation.hasRunOut ? [:] : incoming)
    }
}

extension IncomingEdgeIndex: Sendable where Base: Sendable, VertexDescriptor: Sendable, EdgeDescriptor: Sendable {}
extension IncomingEdgeIndex: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

extension IncomingEdgeIndex: EdgeListGraph where Base: EdgeListGraph {
    /// Lists the base's logical edges in their original order.
    @inlinable
    public func edges() -> Base.Edges { base.edges() }
    /// The number of logical edges.
    @inlinable public var edgeCount: Int { base.edgeCount }
}

extension IncomingEdgeIndex: EdgeLookupGraph where Base: EdgeLookupGraph {
    /// Uses the base's endpoint lookup.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        base.edge(from: source, to: destination)
    }
}

extension IncomingEdgeIndex: AdjacencyGraph where Base: AdjacencyGraph {
    /// Preserves the base's adjacency order and multiplicity.
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> Base.AdjacentVertices { base.adjacentVertices(of: vertex) }
}

extension IncomingEdgeIndex: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// The identity shared by both orientations.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }
    /// Whether both orientations are visible.
    @inlinable public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}

extension IncomingEdgeIndex: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}
extension IncomingEdgeIndex: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}
extension IncomingEdgeIndex: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension IncomingEdgeIndex: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge value.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}

extension IncomingEdgeIndex: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}
extension IncomingEdgeIndex: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The original topological order.
    @inlinable public var topologicalOrder: Base.TopologicalOrder { base.topologicalOrder }
}
extension IncomingEdgeIndex: Forest where Base: Forest {}
extension IncomingEdgeIndex: Tree where Base: Tree {}
extension IncomingEdgeIndex: RootedForest where Base: RootedForest {}
extension IncomingEdgeIndex: RootedTree where Base: RootedTree {
    /// The original root.
    @inlinable public var root: VertexDescriptor { base.root }
}

extension IncomingEdgeIndex: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Reads both child positions together.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) { base.binaryEdges(of: vertex) }
    /// The original left edge.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.leftEdge(of: vertex) }
    /// The original right edge.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.rightEdge(of: vertex) }
}

extension IncomingEdgeIndex: BipartiteGraph where Base: BipartiteGraph {
    /// The original left partition.
    @inlinable
    public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }
    /// The original right partition.
    @inlinable
    public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }
    /// The original assignment, including for isolates.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}
