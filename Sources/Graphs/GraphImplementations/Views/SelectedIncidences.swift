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
    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? { nil }
    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? { nil }
}
extension ComputedEdgePropertyGraph: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}
extension ComputedVertexPropertyGraph: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}
extension CancellableGraphView: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}
extension BipartiteGraphView: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}
extension IncomingEdgeIndex: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {}

extension FilteredGraphView {
    // Explicit pairs already provide a representative and its exact opposite.
    var usesSelectedRows: Bool { base is any SelectedRowListing && !(base is any PairedEdgeList) }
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
