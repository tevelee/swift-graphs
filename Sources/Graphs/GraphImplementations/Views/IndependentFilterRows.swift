// A directed filter reads a different producer on each side. Apply its
// predicates to the reversed input without changing the order of either row.
protocol IncomingFilter: BidirectionalGraph where VertexDescriptor: Hashable {
    associatedtype Input: IncidenceGraph where Input.VertexDescriptor == VertexDescriptor, Input.EdgeDescriptor == EdgeDescriptor
    var incomingFilter: FilteredGraphView<Input> { get }
}

extension IncomingFilter where Self: FilterInput, FilterBase: BidirectionalGraph {
    var incomingFilter: FilteredGraphView<ReversedGraphView<FilterBase>> {
        let filter = lookupView
        var result = filter.base.reversed().filtered(includeVertex: filter.includeVertex, includeEdge: filter.includeEdge)
        result.rowValidatesEndpoints = filter.rowValidatesEndpoints
        return result
    }
}

extension FilteredGraphView: IncomingFilter where Base: BidirectionalGraph, VertexDescriptor: Hashable {}
extension InducedSubgraph: IncomingFilter where Base: BidirectionalGraph {}
extension SelectedEdges: IncomingFilter where Base: BidirectionalGraph, VertexDescriptor: Hashable {}

extension CancellableGraphView: IncomingFilter where Base: IncomingFilter {
    var incomingFilter: FilteredGraphView<CancellableGraphView<Base.Input>> { base.incomingFilter.checkedView() }
}

// Only outgoing incidences are sorted. Reuse the original incoming
// producer without running a comparator or changing its tie order.
extension OrderedIncidences: IncomingFilter where Base: IncomingFilter {
    var incomingFilter: FilteredGraphView<Base.Input> { base.incomingFilter }
}

extension ReversedGraphView: FilterInput where Base: IncomingFilter {
    var lookupView: FilteredGraphView<Base.Input> { base.incomingFilter }
}

extension ReversedGraphView: IncomingFilter where Base: BidirectionalGraph & FilterInput {
    var incomingFilter: FilteredGraphView<Base.FilterBase> { base.lookupView }
}

extension FilterInput {
    // Open the filter at the row boundary, keeping descriptor casts out of the scan.
    func filterReader<Vertex: Hashable, Edge>(at vertex: Vertex) -> IncidenceReader<Vertex, Edge>? {
        guard let key = vertex as? VertexDescriptor else { return nil }
        return lookupView.directedReader(at: key) as? IncidenceReader<Vertex, Edge>
    }
}

extension MemoizedGraph {
    // The usual pending reader belongs to the direction used for endpoint
    // lookup. The other row only needs a cursor if its predicate cancels.
    @usableFromInline
    func independentRow(at vertex: VertexDescriptor, incoming: Bool) -> [EdgeDescriptor]? {
        guard let lookup = cache.lookup, lookup.cancellation.enabled,
            lookup.usesIncomingRow != incoming, cache.capture != .paired,
            !(Base.self is any UndirectedIncidenceGraph.Type)
        else { return nil }

        typealias Reader = IncidenceReader<VertexDescriptor, EdgeDescriptor>
        func makeReader<G: BidirectionalGraph>(_ graph: G) -> Reader? {
            if incoming { return (graph.reversed() as? any FilterInput)?.filterReader(at: vertex) }
            return (graph as? any FilterInput)?.filterReader(at: vertex)
        }
        guard let graph = base as? any BidirectionalGraph else { return nil }
        let revision = cache.revision
        let saved = cache.interrupted.isEmpty ? nil : cache.interrupted[vertex]
        guard let reader = saved ?? makeReader(graph) else { return nil }
        let edges = reader(false, lookup.cancellation)
        if revision == cache.revision {
            if lookup.cancellation.hasRunOut {
                cache.touch(vertex)
                cache.interrupted[vertex] = reader
            } else if saved != nil {
                cache.interrupted[vertex] = nil
            }
        }
        return edges
    }
}

// Computing a property or validating the topology leaves both rows intact.
// Forward the filter itself so a new selection can replay the raw input.
protocol ForwardingFilterInputs: Graph {
    associatedtype Base: Graph where Base.VertexDescriptor == VertexDescriptor, Base.EdgeDescriptor == EdgeDescriptor
    var base: Base { get }
}

extension ForwardingFilterInputs where Base: FilterInput {
    var lookupView: FilteredGraphView<Base.FilterBase> { base.lookupView }
}

extension ForwardingFilterInputs where Base: IncomingFilter {
    var incomingFilter: FilteredGraphView<Base.Input> { base.incomingFilter }
}

extension ComputedEdgePropertyGraph: ForwardingFilterInputs {}
extension ComputedVertexPropertyGraph: ForwardingFilterInputs {}
extension BipartiteGraphView: ForwardingFilterInputs {}
extension DAGView: ForwardingFilterInputs {}

extension ComputedEdgePropertyGraph: FilterInput where Base: FilterInput {}
extension ComputedVertexPropertyGraph: FilterInput where Base: FilterInput {}
extension BipartiteGraphView: FilterInput where Base: FilterInput {}
extension DAGView: FilterInput where Base: FilterInput {}

extension ComputedEdgePropertyGraph: IncomingFilter where Base: IncomingFilter {}
extension ComputedVertexPropertyGraph: IncomingFilter where Base: IncomingFilter {}
extension BipartiteGraphView: IncomingFilter where Base: IncomingFilter {}
extension DAGView: IncomingFilter where Base: IncomingFilter {}
