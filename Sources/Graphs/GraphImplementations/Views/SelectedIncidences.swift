extension UndirectedIncidenceGraph {
    // Checking symmetry alone needs only the outstanding balance per identity.
    func hasCompletePairs(in scan: ((EdgeDescriptor) -> Void) -> Bool) -> Bool {
        scanPairs(in: scan)
    }

    // One split makes every visible incidence directed. Keep both possible
    // listings until the scan finishes so no row needs to be reopened.
    func projectEdges(in scan: ((EdgeDescriptor) -> Void) -> Bool) -> [EdgeDescriptor] {
        var all: [EdgeDescriptor] = []
        var representatives: [EdgeDescriptor] = []
        let symmetric = scanPairs(in: scan) { edge, first in
            all.append(edge)
            if first { representatives.append(edge) }
        }
        guard !hasRunOut else { return [] }
        return symmetric ? representatives : all
    }

    private func scanPairs(in scan: ((EdgeDescriptor) -> Void) -> Bool, visit: ((EdgeDescriptor, Bool) -> Void)? = nil) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        var pairs = IncidencePairs<EdgeDescriptor, EdgeIdentity>()
        let listed = scan { edge in
            let identity = edgeIdentity(of: edge)
            guard !cancellation.hasRunOut else { return }
            let first = pairs.insert(edge, identity: identity)
            visit?(edge, first)
        }
        return listed && !cancellation.hasRunOut && pairs.complete
    }
}

// These views enumerate edges in the original selection's vertex and row order.
// An independent edge list or a reversed view may have a different order.
protocol SelectedRowListing: IncidenceGraph, VertexListGraph, EdgeListGraph where VertexDescriptor: Hashable {
    static var hasSeparateListing: Bool { get }
    // A cache checking symmetry must not install a second cache in the filter.
    var keepsPairs: Bool { get }
    func edges(reading inputs: FilteredGraphInputs<VertexDescriptor, EdgeDescriptor>) -> Edges
    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>?
    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>?
}

struct SelectionOrder<Vertex, Edge> {
    typealias Read = SharedIncidenceRows<Vertex, Edge>.Read
    let listing: Read
    let outgoing: Read
    let incoming: Read?
}

protocol ForwardingSelectedRows: SelectedRowListing {
    associatedtype SelectionBase: SelectedRowListing
    where SelectionBase.VertexDescriptor == VertexDescriptor, SelectionBase.EdgeDescriptor == EdgeDescriptor
    var base: SelectionBase { get }
}

extension ForwardingSelectedRows {
    static var hasSeparateListing: Bool { SelectionBase.hasSeparateListing }
    var keepsPairs: Bool { base.keepsPairs }
    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? { base.orderedSelection() }
    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        base.selectedReader(at: vertex)
    }
}

extension ForwardingSelectedRows where Edges == SelectionBase.Edges {
    func edges(reading inputs: FilteredGraphInputs<VertexDescriptor, EdgeDescriptor>) -> Edges {
        base.edges(reading: inputs)
    }
}

extension CancellableGraphView where Base: SelectedRowListing {
    func edges(reading inputs: FilteredGraphInputs<VertexDescriptor, EdgeDescriptor>) -> Elements<Base.Edges> {
        Elements(base.edges(reading: inputs))
    }
}

extension EdgeListGraph {
    func selectedEdges(using inputs: FilteredGraphInputs<VertexDescriptor, EdgeDescriptor>) -> Edges? {
        func supply<G: SelectedRowListing>(_ graph: G) -> Edges? {
            guard let rows = inputs as? FilteredGraphInputs<G.VertexDescriptor, G.EdgeDescriptor> else { return nil }
            return graph.edges(reading: rows) as? Edges
        }
        guard let selection = self as? any SelectedRowListing else { return nil }
        return supply(selection)
    }
}

extension InducedSubgraph: SelectedRowListing {
    static var hasSeparateListing: Bool { false }
    var keepsPairs: Bool { base.prepareIncidencePairs() }
    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? { nil }
    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? { nil }
}
extension ComputedEdgePropertyGraph: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}
extension ComputedVertexPropertyGraph: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}
extension CancellableGraphView: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}
extension BipartiteGraphView: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}
extension IncomingEdgeIndex: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}

extension FilteredGraphView where Base: SelectedRowListing {
    func edges(reading rows: Inputs) -> Edges {
        // A saved algorithm result can already own the complete original listing.
        if inputs?.edges != nil { return edges() }
        // Each supplied row has passed this filter. Decide symmetry on those
        // incidences before collapsing pairs, including when a filter splits a loop.
        var visible = base.filterEdges { _ in true }
        visible.rowValidatesEndpoints = true
        visible.filtersEdges = filtersEdges
        visible.inputs = rows
        return visible.projectedListing() ?? Edges(baseEdges: base.edges(reading: rows), predicate: { _ in true })
    }
}

extension FilteredGraphView {
    // Even when every edge has a known opposite, listing an induced
    // subgraph reads its rows. Project pairs from those same rows.
    var usesSelectedRows: Bool { base is any SelectedRowListing }
}

extension FilteredGraphView where Base: UndirectedIncidenceGraph, VertexDescriptor: Hashable {
    func retainSelectedRows() -> Bool {
        func capture<G: SelectedRowListing>(_ source: G) -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? {
            source.orderedSelection() as? SelectionOrder<VertexDescriptor, EdgeDescriptor>
        }
        guard let source = base as? any SelectedRowListing else { return false }
        guard let rows = capture(source) else {
            // A bounded memoized view can evict a selected row during the scan.
            // Retain even array rows. Paired inputs already share both directions.
            guard !(base is any PairedIncidenceSource), Base.OutgoingEdges.self is any Collection.Type else { return false }
            let saved = SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>.memoizing { [base] vertex, policy in
                policy.collected(base.outgoingEdges(of: vertex))
            }
            inputs?.row = { [cancellation] in saved($0, cancellation) }
            return true
        }
        inputs?.listing = { [cancellation] in rows.listing($0, cancellation) }
        if let incoming = rows.incoming {
            inputs?.paired = .init(outgoing: rows.outgoing, incoming: incoming)
        } else {
            inputs?.row = { [cancellation] in rows.outgoing($0, cancellation) }
        }
        return true
    }
}

extension FilteredGraphView {
    // Reuse the normal endpoint and predicate checks in original selection order.
    var inListingOrder: Self {
        guard let listing = inputs?.listing else { return self }
        var copy = self
        copy.inputs = Inputs()
        copy.inputs?.row = listing
        return copy
    }
}

extension FilteredGraphView: SelectedRowListing where Base: SelectedRowListing {
    static var hasSeparateListing: Bool { Base.hasSeparateListing }
    var keepsPairs: Bool { !filtersEdges && base.keepsPairs }

    private typealias Reader = IncidenceReader<VertexDescriptor, EdgeDescriptor>

    // Keep the filter's visibility checks and lookup order. Only replace
    // the input iterator, so checked and paired views use their usual paths.
    private func reading(_ start: @escaping (VertexDescriptor, Bool, GraphCancellation) -> (Int) -> EdgeDescriptor?) -> Self {
        var view = self
        view.inputs = Inputs()
        view.inputs?.prefix = start
        return view
    }

    private func rowReader(at vertex: VertexDescriptor) -> Reader {
        pairedRowReader(at: vertex) ?? directedReader(at: vertex)
    }

    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        let traversal: Self
        let listing: Self
        if inputs?.listing != nil {
            traversal = self
            listing = inListingOrder
        } else {
            guard inputs?.row == nil, inputs?.paired == nil, inputs?.prefix == nil,
                let reader = base.selectedReader(at: vertex), let original = reader.listing
            else { return nil }
            traversal = reading { _, incoming, policy in streamIncidences(reader(incoming, policy)) }
            listing = reading { _, _, policy in reader.startListing?(policy) ?? streamIncidences(original(policy)) }
        }
        let sorted = traversal.rowReader(at: vertex)
        let original = listing.directedReader(at: vertex)
        return Reader(
            lookup: sorted.lookup,
            listing: { original(false, $0).lazy.map(unchangedIncidence) },
            read: sorted.read
        ).streaming(listing, at: vertex)
    }

    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? {
        typealias Rows = SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
        func filtered(_ view: Self, incoming: Bool = false) -> Rows.Read {
            Rows.memoizing { vertex, policy in view.rowReader(at: vertex)(incoming, policy) }
        }

        // A previous symmetry check may already own the only copy of the input.
        if inputs?.listing != nil {
            return .init(
                listing: filtered(inListingOrder),
                outgoing: filtered(self),
                incoming: inputs?.paired == nil ? nil : filtered(self, incoming: true)
            )
        }
        guard let source = base.orderedSelection() else { return nil }
        func view(_ read: @escaping Rows.Read) -> Self {
            reading { vertex, _, policy in streamIncidences(read(vertex, policy)) }
        }
        return .init(
            listing: filtered(view(source.listing)),
            outgoing: filtered(view(source.outgoing)),
            incoming: source.incoming.map { filtered(view($0), incoming: true) }
        )
    }
}

// Reversal leaves the selection's edge listing alone. Only paired views
// derive both traversal directions from the rows used by that listing.
extension ReversedGraphView: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing & PairedIncidenceSource {
    static var hasSeparateListing: Bool { true }

    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? {
        if let order = base.orderedSelection(), let incoming = order.incoming {
            return .init(listing: order.listing, outgoing: incoming, incoming: order.outgoing)
        }
        let rows = base.sharedRows()
        return .init(listing: rows.outgoing, outgoing: rows.incoming, incoming: rows.outgoing)
    }

    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        let original = base.selectedReader(at: vertex) ?? base.reader(at: vertex)
        var reversed = IncidenceReader<VertexDescriptor, EdgeDescriptor>(
            lookup: original.lookup,
            listing: original.listing ?? { original(false, $0).lazy.map(unchangedIncidence) }
        ) { incoming, policy in original(!incoming, policy) }
        reversed.startListing = original.startListing
        return reversed
    }
}
