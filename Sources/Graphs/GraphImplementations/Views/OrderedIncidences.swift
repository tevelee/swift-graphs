/// A read-only view that stably sorts each outgoing row when requested.
public struct OrderedIncidences<Base: IncidenceGraph>: IncidenceGraph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor
    /// The graph whose rows are sorted.
    public let base: Base
    fileprivate let precedes: (EdgeDescriptor, EdgeDescriptor) -> Bool

    /// Returns all outgoing incidences in the selected order.
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        GraphCancellation(Base.self).sorted(base.outgoingEdges(of: vertex), by: precedes)
    }
    /// The original degree.
    public func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }
    /// Reads the original source.
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
    /// Reads the original destination.
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }
}
extension OrderedIncidences: VertexListGraph where Base: VertexListGraph {
    /// Preserves vertex iteration order.
    public func vertices() -> Base.Vertices { base.vertices() }
    /// Number of listed vertices.
    public var vertexCount: Int { base.vertexCount }
}
extension OrderedIncidences: BidirectionalGraph where Base: BidirectionalGraph {
    /// Incoming order is unchanged.
    public func incomingEdges(of v: VertexDescriptor) -> Base.IncomingEdges { base.incomingEdges(of: v) }
    /// Incoming degree is unchanged.
    public func inDegree(of v: VertexDescriptor) -> Int { base.inDegree(of: v) }
}
extension OrderedIncidences: EdgeLookupGraph where Base.VertexDescriptor: Equatable {}
extension OrderedIncidences: EdgeListGraph where Base: EdgeListGraph {
    /// Preserves the base edge enumeration.
    public func edges() -> Base.Edges { base.edges() }
    /// The original number of edges.
    public var edgeCount: Int { base.edgeCount }
}
extension OrderedIncidences: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the underlying vertex properties.
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}
extension OrderedIncidences: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the underlying edge properties.
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}
extension OrderedIncidences: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension OrderedIncidences: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// Preserves the identity shared by both orientations.
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }
    /// Whether all orientations are present.
    public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}
extension OrderedIncidences: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension OrderedIncidences {
    /// Reads a cost defined on the original graph.
    public func costFromBase<C>(_ cost: CostDefinition<Base, C>) -> CostDefinition<Self, C> {
        cost.lifted { $0.base }
    }
}
extension IncidenceGraph {
    /// Sorts a row of d incidences in O(d log d) time per access. Chain `memoized()` to reuse sorted rows.
    public func orderingOutgoingEdges(by precedes: @escaping (EdgeDescriptor, EdgeDescriptor) -> Bool) -> OrderedIncidences<Self> {
        .init(base: self, precedes: precedes)
    }
}

extension OrderedIncidences: BipartiteGraph where Base: BipartiteGraph {
    /// Returns the original left partition in vertex order.
    public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }

    /// Returns the original right partition, including isolated vertices.
    public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }

    /// Ordering outgoing edges leaves the vertex's partition unchanged.
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

extension OrderedIncidences: PairedIncidenceSource where Base: PairedIncidenceSource {
    func sharedRows(cancellation: GraphCancellation) -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        let rows = base.sharedRows(cancellation: cancellation)
        // Sorting changes only the outgoing order. Never derive the incoming
        // row from that permutation, or save an interrupted sort.
        var sorted: [VertexDescriptor: [EdgeDescriptor]] = [:]
        func row(_ vertex: VertexDescriptor) -> [EdgeDescriptor] {
            if let hit = sorted[vertex] { return hit }
            let values = try? rows.outgoing(vertex).sorted {
                if cancellation.hasRunOut { throw CancellationError() }
                return precedes($0, $1)
            }
            guard let values, !cancellation.hasRunOut else { return [] }
            sorted[vertex] = values
            return values
        }
        return .init(outgoing: { row($0).lazy.map(unchangedIncidence) }, incoming: rows.incoming)
    }
}

extension OrderedIncidences: ProjectedIncidenceRows where Base: ReversibleIncidenceRows, VertexDescriptor: Hashable {
    @usableFromInline
    func reader(at vertex: VertexDescriptor) -> IncidenceReader<EdgeDescriptor> {
        var original: [EdgeDescriptor]?
        return { incoming, cancellation in
            let edges = original ?? cancellation.collected(base.outgoingEdges(of: vertex))
            guard !cancellation.hasRunOut else { return [] }
            original = edges
            if incoming { return edges.map(\.opposite) }
            return cancellation.sorted(edges, by: precedes)
        }
    }
}
