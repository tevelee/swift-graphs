// Only graph views whose directions can exhaust the same producer need
// this projection. Independent incoming lists remain completely untouched.
struct PairedSearchInput<Vertex: Hashable, Edge> {
    let outgoing: (Vertex) -> AnyIterator<Edge>
    let incoming: (Vertex) -> [Edge]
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
            incoming = { cancellation.collected(read($0, cancellation)) }
            listing = { order.listing($0, cancellation) }
        } else if let rows = shared(paired) {
            outgoing = { AnyIterator(rows.outgoing($0, cancellation).makeIterator()) }
            incoming = { cancellation.collected(rows.incoming($0, cancellation)) }
        } else {
            return nil
        }
    }

    // A sort before reversal affects the incoming order. A lookup
    // through just its underlying filter would discard that ordering.
    fileprivate static func streaming<G: Graph>(_ graph: G) -> Self? {
        func filtered<F: PairedSearchFilter>(_ filter: F) -> Self? {
            filter.searchInput() as? Self
        }
        func stream<F: FilterInput>(_ source: F) -> Self? {
            guard let filter = source.lookupView as? any PairedSearchFilter else { return nil }
            return filtered(filter)
        }
        guard (G.self as? any RowLookup.Type)?.isLazy != false, let source = graph as? any FilterInput else { return nil }
        return stream(source)
    }

    init(outgoing: @escaping (Vertex) -> AnyIterator<Edge>, incoming: @escaping (Vertex) -> [Edge]) {
        self.outgoing = outgoing
        self.incoming = incoming
    }
}

private protocol PairedSearchFilter: PairedIncidenceSource {
    func searchInput() -> PairedSearchInput<VertexDescriptor, EdgeDescriptor>
}

extension FilteredGraphView: PairedSearchFilter where Base: PairedIncidenceSource {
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
            incoming: { vertex in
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
