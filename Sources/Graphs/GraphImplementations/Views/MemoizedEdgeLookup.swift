// Only these views choose an edge in a known row order. Custom indexes
// can have a different tie rule and must keep their own lookup.
protocol RowLookup: Graph where VertexDescriptor: Hashable {
    static var needsPrefix: Bool { get }
    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>
    // The other direction has a separate producer and may have its own sort.
    func independentReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>?
    static var usesIncomingRow: Bool { get }
    static var isLazy: Bool { get }
    static var sortsBothDirections: Bool { get }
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
    static var sortsBothDirections: Bool { false }
}

extension FilteredGraphView: FilterInput, FilterLookup, RowLookup where VertexDescriptor: Hashable {
    var lookupView: Self { self }
}

func sortsOutgoingRows<G: Graph>(_ type: G.Type) -> Bool {
    guard let order = type as? any RowLookup.Type else { return false }
    return !order.isLazy && (!order.usesIncomingRow || order.sortsBothDirections)
}

// Lookup follows its original tie order through reversal. Traversal and
// sorting request a specific direction in the current view instead.
func directedRowReader<G: Graph>(
    _ graph: G,
    at vertex: G.VertexDescriptor,
    incoming: Bool? = nil
) -> IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>?
where G.VertexDescriptor: Hashable {
    func open<View: RowLookup>(_ view: View) -> IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>? {
        guard let key = vertex as? View.VertexDescriptor else { return nil }
        if let incoming, incoming != View.usesIncomingRow {
            return view.independentReader(at: key) as? IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>
        }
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

    func independentReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        base.independentReader(at: vertex)
    }

    static var usesIncomingRow: Bool { Base.usesIncomingRow }
    static var isLazy: Bool { Base.isLazy }
    static var sortsBothDirections: Bool { Base.sortsBothDirections }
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

    func independentReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        guard cache.capacity != 0 else { return base.independentReader(at: vertex) }
        guard cache.capture != .paired else { return nil }
        let incoming = !Base.usesIncomingRow
        let revision = cache.revision
        // Both caches keep the same cursor. Evicting this vertex from the
        // inner cache must not discard the outer cache's interrupted input.
        guard let reader = cache.interrupted[vertex] ?? base.independentReader(at: vertex) else { return nil }
        return .init { [self] _, policy in
            guard !policy.hasRunOut else { return [] }
            if cache.revision == revision, let hit = incoming ? cache.incoming[vertex] : cache.outgoing[vertex] {
                cache.touch(vertex)
                return hit.edges
            }
            let edges = readIndependent(reader, at: vertex, revision: revision, cancellation: policy)
            guard !policy.hasRunOut else { return [] }
            if cache.revision == revision {
                cache.touch(vertex)
                if incoming { cache.incoming[vertex] = .plain(edges) } else { cache.outgoing[vertex] = .plain(edges) }
            }
            return edges
        }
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

extension FilteredGraphView where VertexDescriptor: Hashable {
    // A directed lookup only reads the original source's outgoing row.
    // The other direction has an independent producer, even after reversal.
    func directedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        let view = retainingInput(at: vertex)
        return .init(lookup: view.matchingEdge(at: vertex)) { _, cancellation in
            if cancellation.enabled && !view.cancellation.enabled {
                return Array(view.checkedView().outgoingEdges(of: vertex))
            }
            return Array(view.outgoingEdges(of: vertex))
        }
    }

    private func retainingInput(at vertex: VertexDescriptor) -> Self {
        var view = self
        if inputs?.row == nil, inputs?.paired == nil, inputs?.prefix == nil {
            view.inputs = Inputs()
            if cancellation.enabled, let filtered = base as? any FilterInput, let start = replay(filtered, at: vertex) {
                view.inputs?.prefix = { _, _, _ in start() }
            } else if cancellation.enabled || sortsOutgoingRows(Base.self), let read = directedRowReader(base, at: vertex, incoming: false) {
                // A sort or an inner cache delivers an entire array. Retain
                // its reader too, in case producing that array is interrupted.
                view.inputs?.prefix = { _, _, policy in
                    let row = read(false, policy)
                    return { index in index < row.count ? row[index] : nil }
                }
            } else {
                view.retainPrefixes(singleRow: true) { $0 }
            }
        }
        return view
    }

    // An interrupted inner predicate ends its iterator before the outer
    // filter sees the edge. Restart that iterator over the original prefix
    // on each scan, without pulling the suffix for a successful lookup.
    private func replay<G: FilterInput>(_ filter: G, at vertex: VertexDescriptor) -> (() -> (Int) -> EdgeDescriptor?)? {
        guard let key = vertex as? G.VertexDescriptor else { return nil }
        let view = filter.lookupView.retainingInput(at: key)
        // Each scan requests consecutive positions starting at zero. Only
        // the underlying input needs a buffer, so stream the visible edges.
        let start: () -> (Int) -> G.EdgeDescriptor? = {
            var iterator = view.outgoingEdges(of: key).makeIterator()
            return { _ in iterator.next() }
        }
        return (start as Any) as? () -> (Int) -> EdgeDescriptor?
    }
}
