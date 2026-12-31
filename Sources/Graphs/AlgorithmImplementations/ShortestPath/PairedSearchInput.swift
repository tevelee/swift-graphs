// Only graph views whose directions can exhaust the same producer need
// this projection. Independent incoming lists remain completely untouched.
struct PairedSearchInput<Vertex: Hashable, Edge> {
    let outgoing: (Vertex) -> AnyIterator<Edge>
    let incoming: (Vertex, [Edge]) -> [Edge]
    var listing: ((Vertex) -> LazyMapSequence<[Edge], Edge>)?

    init?<G: IncidenceGraph>(_ graph: G) where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        guard !(G.self is any RepeatableIncidenceRows.Type), let paired = graph as? any PairedIncidenceSource,
            !type(of: paired).canFlipSavedRows
        else { return nil }
        let cancellation = GraphCancellation(G.self)
        typealias Order = SelectionOrder<Vertex, Edge>
        func selected<S: SelectedRowListing>(_ selection: S) -> Order? {
            selection.orderedSelection() as? Order
        }
        func shared<S: PairedIncidenceSource>(_ source: S) -> SharedIncidenceRows<Vertex, Edge>? {
            source.sharedRows() as? SharedIncidenceRows<Vertex, Edge>
        }
        if let input = Self.streaming(graph) {
            self = input
        } else if let selection = graph as? any SelectedRowListing, let order = selected(selection), let read = order.incoming {
            outgoing = { AnyIterator(order.outgoing($0, cancellation).makeIterator()) }
            incoming = { vertex, _ in cancellation.collected(read(vertex, cancellation)) }
            listing = { order.listing($0, cancellation) }
        } else if let rows = shared(paired) {
            outgoing = { AnyIterator(rows.outgoing($0, cancellation).makeIterator()) }
            incoming = { vertex, _ in cancellation.collected(rows.incoming(vertex, cancellation)) }
        } else {
            return nil
        }
    }

    // A sort before reversal affects the incoming order. A lookup
    // through just its underlying filter would discard that ordering.
    fileprivate static func streaming<G: Graph>(_ graph: G) -> Self? {
        func filtered<F: StreamingPairedSearch>(_ filter: F) -> Self? {
            filter.searchInput() as? Self
        }
        func stream<F: FilterInput>(_ source: F) -> Self? {
            guard let filter = source.lookupView as? any StreamingPairedSearch else { return nil }
            return filtered(filter)
        }
        if let source = graph as? any StreamingPairedSearch { return filtered(source) }
        guard (G.self as? any RowLookup.Type)?.isLazy != false, let source = graph as? any FilterInput else { return nil }
        return stream(source)
    }

    init(outgoing: @escaping (Vertex) -> AnyIterator<Edge>, incoming: @escaping (Vertex, [Edge]) -> [Edge]) {
        self.outgoing = outgoing
        self.incoming = incoming
    }
}

private protocol StreamingPairedSearch: PairedIncidenceSource {
    func searchInput() -> PairedSearchInput<VertexDescriptor, EdgeDescriptor>
}

extension FilteredGraphView: StreamingPairedSearch where Base: PairedIncidenceSource {
    fileprivate func searchInput() -> PairedSearchInput<VertexDescriptor, EdgeDescriptor> {
        // A selection can enclose another lazy filter. Pass its outgoing
        // cursor through this predicate instead of collecting the entire
        // inner row. The original opposite order still belongs to the base.
        if inputs?.row == nil, inputs?.paired == nil, inputs?.prefix == nil,
            let inner = PairedSearchInput<VertexDescriptor, EdgeDescriptor>.streaming(base)
        {
            var view = self
            view.inputs = Inputs()
            view.inputs?.prefix = { vertex, _, _ in
                let row = IncidencePrefix(inner.outgoing(vertex))
                return row.element
            }
            return .init(outgoing: { AnyIterator(view.outgoingEdges(of: $0).makeIterator()) }, incoming: inner.incoming)
        }

        // A discovery limit may stop in the middle of a row. Buffer the raw
        // prefix on a query-local copy before applying directional predicates.
        let view = sharingPairedRows()
        return .init(
            outgoing: { AnyIterator(view.outgoingEdges(of: $0).makeIterator()) },
            incoming: { vertex, _ in
                // The result filters by the recorded predecessor descriptors.
                // Keep the raw opposite order without testing each edge again.
                guard let prefix = view.inputs?.prefix else { return Array(view.incomingEdges(of: vertex)) }
                let read = prefix(vertex, true, view.cancellation)
                var row: [EdgeDescriptor] = []
                while !view.cancellation.hasRunOut, let edge = read(row.count) { row.append(edge) }
                return row
            }
        )
    }
}

// Sorting outgoing edges before reversal leaves the search direction lazy.
// Only a completed search can need the opposite sort, and only for ties.
private protocol PairedSearchOrder: PairedIncidenceSource {
    func reversedSearchInput() -> PairedSearchInput<VertexDescriptor, EdgeDescriptor>
}

extension ReversedGraphView: StreamingPairedSearch where Base: PairedSearchOrder {
    fileprivate func searchInput() -> PairedSearchInput<VertexDescriptor, EdgeDescriptor> {
        base.reversedSearchInput()
    }
}

extension OrderedIncidences: PairedSearchOrder where Base: PairedIncidenceSource, Base.EdgeDescriptor: Hashable {
    fileprivate func reversedSearchInput() -> PairedSearchInput<VertexDescriptor, EdgeDescriptor> {
        typealias Input = PairedSearchInput<VertexDescriptor, EdgeDescriptor>
        let reverse = base.reversed()
        // An unfiltered view needs the same raw prefix, with no additional
        // endpoint checks or vertex predicate.
        var raw = reverse.filterVertices { _ in true }
        raw.remainingVertexRule = nil
        let input = Input.streaming(reverse) ?? raw.searchInput()
        let cancellation = GraphCancellation(Base.self)
        return .init(
            outgoing: input.outgoing,
            incoming: { vertex, winners in
                // Raw rows can include hidden edges. Never pass those to a
                // comparator supplied for the visible graph.
                let visible = Set(cancellation.elements(winners))
                guard !cancellation.hasRunOut else { return [] }
                var row = cancellation.elements(input.incoming(vertex, winners)).filter(visible.contains)
                sort(&row, cancellation)
                return row
            }
        )
    }
}
