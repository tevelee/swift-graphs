// Only these views choose an edge in a known row order. Custom indexes
// can have a different tie rule and must keep their own lookup.
protocol RowLookup: Graph where VertexDescriptor: Hashable {
    static var needsPrefix: Bool { get }
    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>
    static var usesIncomingRow: Bool { get }
    static var isLazy: Bool { get }
}

// A cancellation boundary can sit on either side of the predicate.
// Keep access to the filter without changing which view owns edge lookup.
protocol FilterInput: Graph where VertexDescriptor: Hashable {
    associatedtype FilterBase: IncidenceGraph where FilterBase.VertexDescriptor == VertexDescriptor, FilterBase.EdgeDescriptor == EdgeDescriptor
    var lookupView: FilteredGraphView<FilterBase> { get }
}

extension CancellableGraphView: FilterInput where Base: FilterInput {
    var lookupView: FilteredGraphView<CancellableGraphView<Base.FilterBase>> { base.lookupView.checkedView() }
}

protocol FilterLookup: RowLookup, FilterInput {}
extension FilterLookup {
    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        lookupView.directedReader(at: vertex)
    }

    static var needsPrefix: Bool {
        // Sorting produces an array, but producing it again may consume a
        // single-pass source. Keep that array even through forwarding views.
        !(FilterBase.self is any RepeatableIncidenceRows.Type) || !(FilterBase.OutgoingEdges.self is any Collection.Type)
            || sortsOutgoingRows(FilterBase.self)
    }
    static var usesIncomingRow: Bool { false }
    static var isLazy: Bool { true }
}

extension FilteredGraphView: FilterInput, FilterLookup, RowLookup where VertexDescriptor: Hashable {
    var lookupView: Self { self }
}

func sortsOutgoingRows<G: Graph>(_ type: G.Type) -> Bool {
    guard let order = type as? any RowLookup.Type else { return false }
    return !order.isLazy && !order.usesIncomingRow
}

func directedRowReader<G: Graph>(_ graph: G, at vertex: G.VertexDescriptor) -> IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>?
where G.VertexDescriptor: Hashable {
    func open<View: RowLookup>(_ view: View) -> IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>? {
        guard let key = vertex as? View.VertexDescriptor else { return nil }
        return view.directedReader(at: key) as? IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>
    }
    guard let view = graph as? any RowLookup else { return nil }
    return open(view)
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

    func matchingEdge(at vertex: VertexDescriptor) -> IncidenceLookup<VertexDescriptor, EdgeDescriptor> {
        IncidenceLookup { [self] index, destination, cancellation in
            if index.complete {
                guard includeVertex(vertex), !cancellation.hasRunOut, includeVertex(destination), !cancellation.hasRunOut else { return nil }
                return index.matches[destination]
            }
            var candidates: [VertexDescriptor: EdgeDescriptor] = [:]
            func accepts(_ other: VertexDescriptor, _ edge: EdgeDescriptor) -> Bool {
                if other == destination { return true }
                // Both equality and hashing can cancel before the next index operation.
                if !cancellation.hasRunOut, candidates[other] == nil, !cancellation.hasRunOut {
                    candidates[other] = edge
                }
                return false
            }
            // Cancellation can be enabled outside the filter on any one query.
            let match: EdgeDescriptor?
            if cancellation.enabled && !self.cancellation.enabled {
                let checked = checkedView()
                guard checked.includesEndpoints(vertex, destination) else { return nil }
                match = checked.firstCandidate(from: vertex, matching: accepts)
            } else {
                guard includesEndpoints(vertex, destination) else { return nil }
                match = firstCandidate(from: vertex, matching: accepts)
            }
            guard !cancellation.hasRunOut else { return nil }
            if let match {
                index.matches[destination] = match
            } else {
                index.matches = candidates
                index.complete = true
            }
            return match
        }
    }
}
