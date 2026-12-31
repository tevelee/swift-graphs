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
    // A reversal can put the listing and the outgoing traversal on independent inputs.
    static var capturesBothDirections: Bool { get }
    // A cache checking symmetry must not install a second cache in the filter.
    var keepsPairs: Bool { get }
    func edges(reading inputs: FilteredGraphInputs<VertexDescriptor, EdgeDescriptor>) -> Edges
    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>?
    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>?
}

extension SharedIncidenceRows where Vertex: Hashable {
    // When reversal puts the listing on the incoming side, use the same
    // reader for both. Defer any incoming sort until a caller needs the row.
    static func incomingSelection<G: IncidenceGraph>(
        for type: G.Type,
        reader: @escaping (Vertex) -> IncidenceReader<Vertex, Edge>?
    ) -> Read? where G.VertexDescriptor == Vertex, G.EdgeDescriptor == Edge {
        guard (type as? any SelectedRowListing.Type)?.capturesBothDirections == true else { return nil }
        return memoizing { vertex, policy in
            guard let input = reader(vertex), !policy.hasRunOut else { return [] }
            return input(true, policy)
        }
    }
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
    static var capturesBothDirections: Bool { SelectionBase.capturesBothDirections }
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
    @usableFromInline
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
    static var capturesBothDirections: Bool { false }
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
        visible.remainingVertexRule = nil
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
        var copy = listingBothEnds
        copy.inputs = Inputs()
        copy.inputs?.row = listing
        return copy
    }

    // A reversed selection lists each edge under the vertex where it ends.
    // The row check of that end would miss an excluded source at the other.
    fileprivate var listingBothEnds: Self {
        guard (Base.self as? any SelectedRowListing.Type)?.capturesBothDirections == true, let vertexRule = remainingVertexRule else { return self }
        var copy = Self(base: base, includeVertex: includeVertex) { [base, includeEdge, cancellation] edge in
            guard includeEdge(edge), !cancellation.hasRunOut, let source = base.source(of: edge), !cancellation.hasRunOut else { return false }
            return vertexRule(source)
        }
        copy.remainingVertexRule = vertexRule
        return copy
    }
}

extension FilteredGraphView: SelectedRowListing where Base: SelectedRowListing {
    static var hasSeparateListing: Bool { Base.hasSeparateListing }
    static var capturesBothDirections: Bool { Base.capturesBothDirections }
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
        if let paired = pairedRowReader(at: vertex) { return paired }
        let outgoing = directedReader(at: vertex)
        guard Base.capturesBothDirections, let incoming = independentReader(at: vertex) else { return outgoing }
        return outgoing.withIncoming(incoming)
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
            listing = listingBothEnds.reading { _, _, policy in reader.startListing?(policy) ?? streamIncidences(original(policy)) }
        }
        let sorted = traversal.rowReader(at: vertex)
        let original = listing.directedReader(at: vertex)
        return sorted.streaming(listing, at: vertex) { original(false, $0).lazy.map(unchangedIncidence) }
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
        func view(_ read: @escaping Rows.Read, of filter: Self? = nil) -> Self {
            (filter ?? self).reading { vertex, _, policy in streamIncidences(read(vertex, policy)) }
        }
        return .init(
            listing: filtered(view(source.listing, of: listingBothEnds)),
            outgoing: filtered(view(source.outgoing)),
            incoming: source.incoming.map { filtered(view($0), incoming: true) }
        )
    }
}

extension IncidenceReader {
    // Each directed reader owns one prefix. Keep lookup on its original
    // producer and only open the other direction when a traversal asks for it.
    func withIncoming(_ incoming: Self) -> Self {
        var reader = Self(lookup: lookup) { reverse, policy in
            (reverse ? incoming : self)(false, policy)
        }
        reader.order = order
        return reader
    }
}

// Reversal swaps the two traversals but leaves the edge listing in base order.
extension ReversedGraphView: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing & BidirectionalGraph {
    static var hasSeparateListing: Bool { true }
    static var capturesBothDirections: Bool { true }

    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? {
        typealias Rows = SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
        let order = base.orderedSelection()
        if let order, let incoming = order.incoming {
            return .init(listing: order.listing, outgoing: incoming, incoming: order.outgoing)
        }
        if let rows = base.pairedRows() {
            return .init(listing: rows.outgoing, outgoing: rows.incoming, incoming: rows.outgoing)
        }
        let outgoing = order?.outgoing ?? Rows.memoizing { vertex, policy in policy.collected(base.outgoingEdges(of: vertex)) }
        let incoming = Rows.memoizing { vertex, policy in policy.collected(base.incomingEdges(of: vertex)) }
        return .init(listing: order?.listing ?? outgoing, outgoing: incoming, incoming: outgoing)
    }

    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        typealias Reader = IncidenceReader<VertexDescriptor, EdgeDescriptor>
        var original: Reader =
            base.selectedReader(at: vertex) ?? base.pairedRowReader(at: vertex)
            ?? directedRowReader(base, at: vertex, incoming: false) ?? base.filterVertices { _ in true }.directedReader(at: vertex)
        if !Base.capturesBothDirections, !(base is any PairedIncidenceSource) {
            let incoming =
                directedRowReader(base, at: vertex, incoming: true)
                ?? .init { _, policy in policy.collected(base.incomingEdges(of: vertex)) }
            original = original.withIncoming(incoming)
        }
        var reversed = Reader(lookup: original.lookup) { incoming, policy in
            original(!incoming, policy)
        }
        reversed.order = .init(
            read: original.listing ?? { original(false, $0).lazy.map(unchangedIncidence) },
            start: original.startListing
        )
        return reversed
    }
}
