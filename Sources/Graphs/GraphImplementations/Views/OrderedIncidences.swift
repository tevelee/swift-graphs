/// A read-only view that stably sorts each outgoing row when requested.
///
/// If the source provides single-pass rows, apply `memoized()` after sorting
/// and filtering to share each retained row between lookup and traversal.
/// An interrupted sort can keep the original row until the next attempt.
public struct OrderedIncidences<Base: IncidenceGraph>: IncidenceGraph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor
    /// The graph whose rows are sorted.
    public let base: Base
    private let sort: (inout [EdgeDescriptor], GraphCancellation) -> Void

    @usableFromInline
    init(base: Base, sort: @escaping (inout [EdgeDescriptor], GraphCancellation) -> Void) {
        self.base = base
        self.sort = sort
    }

    /// Returns all outgoing incidences in the selected order.
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        let cancellation = GraphCancellation(Base.self)
        var edges = cancellation.collected(base.outgoingEdges(of: vertex))
        sort(&edges, cancellation)
        return edges
    }
    /// The original degree.
    public func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }
    /// Reads the original source.
    @inlinable public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
    /// Reads the original destination.
    @inlinable public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }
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
extension OrderedIncidences: EdgeLookupGraph where Base.VertexDescriptor: Equatable {
    /// Returns the first matching outgoing edge while the query is active.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        firstEdgeInView(from: source, to: destination)
    }
}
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
    @inlinable
    public func orderingOutgoingEdges(by precedes: @escaping (EdgeDescriptor, EdgeDescriptor) -> Bool) -> OrderedIncidences<Self> {
        // Specialize the entire sort where the caller knows the edge type.
        // A memoized reader can then cross the generic boundary once per row.
        .init(base: self) { edges, cancellation in
            cancellation.sort(&edges, by: precedes)
        }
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
    func sharedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        let rows = base.sharedRows()
        // Sorting changes only the outgoing order. Never derive the incoming
        // row from that permutation, or save an interrupted sort.
        let sorted = SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>.memoizing { vertex, cancellation in
            var edges = cancellation.collected(rows.outgoing(vertex, cancellation))
            sort(&edges, cancellation)
            return edges
        }
        return .init(outgoing: sorted, incoming: rows.incoming)
    }

    func reader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        let read = base.reader(at: vertex)
        return .init { incoming, cancellation in
            var edges = read(incoming, cancellation)
            if !incoming { sort(&edges, cancellation) }
            return edges
        }
    }
}

extension OrderedIncidences: RowLookup where VertexDescriptor: Hashable {
    static var needsPrefix: Bool { false }
    static var isLazy: Bool { false }
    static var usesIncomingRow: Bool { false }

    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        var input: IncidenceReader<VertexDescriptor, EdgeDescriptor>?
        var original: [EdgeDescriptor]?
        var ordered: [EdgeDescriptor]?
        return .init { _, cancellation in
            guard !cancellation.hasRunOut else { return [] }
            if let ordered { return ordered }
            var edges: [EdgeDescriptor]
            if let original {
                edges = original
            } else {
                // A filter can stop before it has consumed the whole input.
                // Keep its cursor until it returns a complete row.
                if cancellation.enabled, let order = Base.self as? any RowLookup.Type, !order.usesIncomingRow {
                    input = input ?? directedRowReader(base, at: vertex)
                }
                edges = input?(false, cancellation) ?? cancellation.collected(base.outgoingEdges(of: vertex))
                guard !cancellation.hasRunOut else { return [] }
                input = nil
                // Only an interruptible sort needs the original row for retry.
                if cancellation.enabled { original = edges }
            }
            sort(&edges, cancellation)
            guard !cancellation.hasRunOut else { return [] }
            ordered = edges
            original = nil
            return edges
        }
    }
}

extension OrderedIncidences: SelectedRowListing where Base: SelectedRowListing {
    // Row traversal follows every stable sort. Edge enumeration keeps the
    // original selection order and never has to invoke the comparator.
    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? {
        typealias Rows = SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
        func shared<G: PairedIncidenceSource>(_ source: G) -> Rows? {
            source.sharedRows() as? Rows
        }
        let previous = base.orderedSelection()
        let paired = previous == nil ? (base as? any PairedIncidenceSource).flatMap { shared($0) } : nil
        let read =
            previous?.outgoing ?? paired?.outgoing
            ?? Rows.memoizing { vertex, policy in
                policy.collected(base.outgoingEdges(of: vertex))
            }
        let sorted = Rows.memoizing { vertex, policy in
            var values = policy.collected(read(vertex, policy))
            sort(&values, policy)
            return values
        }
        return .init(listing: previous?.listing ?? read, outgoing: sorted, incoming: previous?.incoming ?? paired?.incoming)
    }
}
