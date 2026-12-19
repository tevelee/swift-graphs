// Only these views choose an edge in a known row order. Custom indexes
// can have a different tie rule and must keep their own lookup.
protocol RowLookup: Graph where VertexDescriptor: Hashable {
    static var needsPrefix: Bool { get }
    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>
    static var usesIncomingRow: Bool { get }
    static var isLazy: Bool { get }
}

protocol FilterLookup: RowLookup {
    associatedtype Base: IncidenceGraph
}
extension FilterLookup {
    static var needsPrefix: Bool { !(Base.OutgoingEdges.self is any Collection.Type) }
    static var usesIncomingRow: Bool { false }
    static var isLazy: Bool { true }
}

extension FilteredGraphView: FilterLookup, RowLookup where VertexDescriptor: Hashable {}

extension OrderedIncidences: RowLookup where VertexDescriptor: Hashable {
    static var needsPrefix: Bool { false }
    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        .init { _, _ in outgoingEdges(of: vertex) }
    }

    static var isLazy: Bool { false }
    static var usesIncomingRow: Bool { false }
}

extension ReversedGraphView: ForwardingLookup, RowLookup where Base: RowLookup {
    static var usesIncomingRow: Bool { !Base.usesIncomingRow }
}

protocol ForwardingLookup: RowLookup {
    associatedtype Base: RowLookup where Base.VertexDescriptor == VertexDescriptor, Base.EdgeDescriptor == EdgeDescriptor
    var base: Base { get }
}

extension ForwardingLookup {
    static var needsPrefix: Bool { Base.needsPrefix }
    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        base.directedReader(at: vertex)
    }

    static var usesIncomingRow: Bool { Base.usesIncomingRow }
    static var isLazy: Bool { Base.isLazy }
}

extension ComputedEdgePropertyGraph: ForwardingLookup, RowLookup where Base: RowLookup {}
extension ComputedVertexPropertyGraph: ForwardingLookup, RowLookup where Base: RowLookup {}
extension CancellableGraphView: ForwardingLookup, RowLookup where Base: RowLookup {}
extension BipartiteGraphView: ForwardingLookup, RowLookup where Base: RowLookup {}
extension DAGView: ForwardingLookup, RowLookup where Base: RowLookup {}
extension MemoizedGraph: ForwardingLookup, RowLookup where Base: RowLookup {
    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        snapshotReader(at: vertex, fixedIncoming: Base.usesIncomingRow, makeReader: base.directedReader)
    }
}

@usableFromInline
struct MemoizedEdgeLookup {
    @usableFromInline let usesIncomingRow: Bool
    @usableFromInline let isLazy: Bool
    @usableFromInline let cancellation: GraphCancellation

    @usableFromInline
    init?<G: Graph>(_ type: G.Type, capacity: Int?, projectsRows: Bool) {
        guard capacity != 0, let order = type as? any RowLookup.Type else { return nil }
        if order.isLazy && !projectsRows {
            guard order.needsPrefix, !(type is any PairedIncidenceSource.Type) else { return nil }
        }
        isLazy = order.isLazy
        usesIncomingRow = order.usesIncomingRow
        cancellation = GraphCancellation(type)
    }
}

extension FilteredGraphView where VertexDescriptor: Hashable {
    func checkedView() -> FilteredGraphView<CancellableGraphView<Base>> {
        var checked = FilteredGraphView<CancellableGraphView<Base>>(
            base: CancellableGraphView(base: base),
            includeVertex: includeVertex,
            includeEdge: includeEdge
        )
        checked.inputs = inputs
        checked.rowValidatesEndpoints = rowValidatesEndpoints
        checked.retainedEndpoints = retainedEndpoints
        return checked
    }

    func matchingEdge(at vertex: VertexDescriptor) -> (VertexDescriptor, GraphCancellation) -> EdgeDescriptor? {
        // A memoized reader belongs to one vertex and one filter. Only
        // remember successful matches, so storage is bounded by the row
        // even when callers query arbitrarily many absent destinations.
        var matches: [VertexDescriptor: EdgeDescriptor] = [:]
        func lookup(_ destination: VertexDescriptor, _ cancellation: GraphCancellation) -> EdgeDescriptor? {
            guard !cancellation.hasRunOut else { return nil }
            if let match = matches[destination] { return match }
            // Cancellation can be enabled outside the filter on any one query.
            let match: EdgeDescriptor?
            if cancellation.enabled && !self.cancellation.enabled {
                match = checkedView().edge(from: vertex, to: destination)
            } else {
                match = self.edge(from: vertex, to: destination)
            }
            guard let match, !cancellation.hasRunOut else { return nil }
            matches[destination] = match
            return match
        }
        return lookup
    }
}
