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
    @usableFromInline let cancellation: GraphCancellation
    @usableFromInline let sort: (inout [EdgeDescriptor], GraphCancellation) -> Void

    @inlinable
    init(base: Base, cancellation: GraphCancellation = GraphCancellation(Base.self), sort: @escaping (inout [EdgeDescriptor], GraphCancellation) -> Void) {
        self.base = base
        self.cancellation = cancellation
        self.sort = sort
    }

    /// Returns all outgoing incidences in the selected order.
    /// Wrapping this view in `withTaskCancellation` interrupts both collection and sorting.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> [EdgeDescriptor] {
        var edges = cancellation.collected(base.outgoingEdges(of: vertex))
        sort(&edges, cancellation)
        return edges
    }
    /// The original degree.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { base.outDegree(of: vertex) }
    /// Reads the original source.
    @inlinable public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }
    /// Reads the original destination.
    @inlinable public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }
}
extension OrderedIncidences: VertexListGraph where Base: VertexListGraph {
    /// Preserves vertex iteration order.
    @inlinable
    public func vertices() -> Base.Vertices { base.vertices() }
    /// Number of listed vertices.
    @inlinable
    public var vertexCount: Int { base.vertexCount }
}
extension OrderedIncidences: BidirectionalGraph where Base: BidirectionalGraph {
    /// Incoming order is unchanged.
    @inlinable
    public func incomingEdges(of v: VertexDescriptor) -> Base.IncomingEdges { base.incomingEdges(of: v) }
    /// Incoming degree is unchanged.
    @inlinable
    public func inDegree(of v: VertexDescriptor) -> Int { base.inDegree(of: v) }
}
extension OrderedIncidences: EdgeLookupGraph where Base.VertexDescriptor: Equatable {
    /// Returns the first matching outgoing edge while the query is active.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        guard !excludesEndpoint(from: source, to: destination) else { return nil }
        return firstEdgeInView(from: source, to: destination)
    }
}
extension OrderedIncidences: EdgeListGraph where Base: EdgeListGraph {
    /// Preserves the base edge enumeration.
    @inlinable
    public func edges() -> Base.Edges { base.edges() }
    /// The original number of edges.
    @inlinable
    public var edgeCount: Int { base.edgeCount }
}
extension OrderedIncidences: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the underlying vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}
extension OrderedIncidences: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the underlying edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}
extension OrderedIncidences: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}
extension OrderedIncidences: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// Preserves the identity shared by both orientations.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }
    /// Whether all orientations are present.
    @inlinable
    public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}
extension OrderedIncidences: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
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
    @inlinable
    public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }

    /// Returns the original right partition, including isolated vertices.
    @inlinable
    public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }

    /// Ordering outgoing edges leaves the vertex's partition unchanged.
    @inlinable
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

    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        let read = base.reader(at: vertex, needsLookup: false)
        return .init(read: sortedProjection(read.read))
    }
}

extension OrderedIncidences: RowLookup where VertexDescriptor: Hashable {
    static var needsPrefix: Bool { false }
    static var isLazy: Bool { false }
    static var usesIncomingRow: Bool { false }

    static var sortsBothDirections: Bool {
        // A later selection may need to replay a sorted array on either side.
        guard let order = Base.self as? any RowLookup.Type else { return false }
        return !order.isLazy && (order.usesIncomingRow || order.sortsBothDirections)
    }

    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        sortedReader(at: vertex, using: nil, keepsListing: false)
    }

    func independentReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        // The incoming row keeps the base order, including a sort before reversal.
        directedRowReader(base, at: vertex, incoming: true)
    }

    private func sortedReader(
        at vertex: VertexDescriptor,
        using source: IncidenceReader<VertexDescriptor, EdgeDescriptor>?,
        keepsListing: Bool
    ) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        var input = source
        var prefix: IncidencePrefix<Base.OutgoingEdges.Iterator>?
        var original: [EdgeDescriptor]?
        var ordered: [EdgeDescriptor]?
        func prepareInput() {
            if input == nil {
                input = directedRowReader(base, at: vertex, incoming: false)
            }
        }

        func row(_ policy: GraphCancellation) -> [EdgeDescriptor] {
            guard !policy.hasRunOut else { return [] }
            if let original { return original }
            // A filter can stop partway through its input. Keep the cursor
            // until it returns a complete row, even across a cancelled sort.
            if policy.enabled { prepareInput() }
            let values: [EdgeDescriptor]
            if let input {
                values = input(false, policy)
            } else if policy.enabled || prefix != nil {
                // A plain provider may return its iterator only once. Keep
                // the cancelling element as well as the unconsumed suffix.
                if prefix == nil { prefix = IncidencePrefix.memoizing(base.outgoingEdges(of: vertex)) }
                guard let cursor = prefix else { return [] }
                while !policy.hasRunOut, cursor.element(at: cursor.values.count) != nil {}
                guard !policy.hasRunOut else { return [] }
                values = cursor.values
                prefix = nil
            } else {
                values = Array(base.outgoingEdges(of: vertex))
            }
            guard !policy.hasRunOut else { return [] }
            if keepsListing || policy.enabled { original = values }
            // Only a supplied reader can own a paired direction or an
            // earlier ordering. Release a temporary directed prefix.
            if source == nil { input = nil }
            return values
        }

        let listing: ((GraphCancellation) -> LazyMapSequence<[EdgeDescriptor], EdgeDescriptor>)?
        if keepsListing {
            listing = source?.listing ?? { row($0).lazy.map(unchangedIncidence) }
        } else {
            listing = nil
        }
        var reader = IncidenceReader<VertexDescriptor, EdgeDescriptor> { incoming, policy in
            guard !policy.hasRunOut else { return [] }
            if incoming, keepsListing { return input?(true, policy) ?? [] }
            if let ordered { return ordered }
            var values = row(policy)
            sort(&values, policy)
            guard !policy.hasRunOut else { return [] }
            ordered = values
            if !keepsListing { original = nil }
            return values
        }
        if keepsListing {
            reader.order = .init(read: listing) { policy in
                // After a complete read, use the saved listing. Before it,
                // open the same cursor the first sort will consume.
                guard original == nil else { return nil }
                prepareInput()
                return input?.startListing?(policy)
            }
        }
        return reader
    }
}

extension OrderedIncidences: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {
    static var hasSeparateListing: Bool { true }

    // Row traversal follows every stable sort. Edge enumeration keeps the
    // original selection order and never has to invoke the comparator.
    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? {
        typealias Rows = SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
        let previous = base.orderedSelection()
        let paired = previous == nil ? base.pairedRows() : nil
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

    // A cache entry owns a single vertex. Avoid building a dictionary of
    // selected rows, or capturing all the entries of an inner cache.
    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        // Sorting must read the entire row before it can return a match.
        // Leave the unsorted filter's lookup index unallocated.
        let input = base.selectedReader(at: vertex) ?? base.pairedRowReader(at: vertex, needsLookup: false)
        return sortedReader(at: vertex, using: input, keepsListing: true)
    }
}
