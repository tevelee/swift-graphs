// A directed filter reads a different producer on each side. Apply its
// predicates to the reversed input without changing the order of either row.
protocol IncomingFilter: BidirectionalGraph where VertexDescriptor: Equatable {
    associatedtype Input: IncidenceGraph where Input.VertexDescriptor == VertexDescriptor, Input.EdgeDescriptor == EdgeDescriptor
    var incomingFilter: FilteredGraphView<Input> { get }
}

extension IncomingFilter where Self: FilteredRowLookup, FilterBase: BidirectionalGraph {
    var incomingFilter: FilteredGraphView<ReversedGraphView<FilterBase>> {
        let filter = lookupView
        var result = filter.base.reversed().filtered(includeVertex: filter.includeVertex, includeEdge: filter.includeEdge)
        result.remainingVertexRule = filter.remainingVertexRule
        // A saved selection or a symmetry check may already own the only
        // copy of both directions. Reverse the readers with the base.
        if result.inputs == nil, filter.inputs?.paired != nil || filter.inputs?.prefix != nil {
            result.inputs = .init()
        }
        result.inputs?.paired = filter.inputs?.paired?.reversed()
        if let read = filter.inputs?.prefix {
            result.inputs?.prefix = { vertex, incoming, policy in read(vertex, !incoming, policy) }
        }
        return result
    }
}

extension FilteredGraphView: IncomingFilter where Base: BidirectionalGraph, VertexDescriptor: Equatable {}
extension InducedSubgraph: IncomingFilter where Base: BidirectionalGraph {}
extension SelectedEdges: IncomingFilter where Base: BidirectionalGraph, VertexDescriptor: Equatable {}

extension CancellableGraphView: IncomingFilter where Base: IncomingFilter {
    var incomingFilter: FilteredGraphView<CancellableGraphView<Base.Input>> { base.incomingFilter.checkedView() }
}

// Only outgoing incidences are sorted. Reuse the original incoming
// producer without running a comparator or changing its tie order.
extension OrderedIncidences: IncomingFilter where Base: IncomingFilter {
    var incomingFilter: FilteredGraphView<Base.Input> { base.incomingFilter }
}

extension ReversedGraphView: FilterInput where Base: IncomingFilter, VertexDescriptor: Hashable {}

extension ReversedGraphView: FilteredRowLookup where Base: IncomingFilter {
    var lookupView: FilteredGraphView<Base.Input> { base.incomingFilter }
}

extension ReversedGraphView: IncomingFilter where Base: BidirectionalGraph & FilteredRowLookup {
    var incomingFilter: FilteredGraphView<Base.FilterBase> { base.lookupView }
}

extension FilterLookup {
    func independentReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        func open<G: IncomingFilter & FilterInput>(_ graph: G) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
            guard let key = vertex as? G.VertexDescriptor else { return nil }
            return graph.incomingFilter.directedReader(at: key) as? IncidenceReader<VertexDescriptor, EdgeDescriptor>
        }
        guard let graph = self as? any IncomingFilter & FilterInput else { return nil }
        return open(graph)
    }
}

extension MemoizedGraph {
    // A key callback can clear the live dictionary while a retry finds its cursor.
    func interruptedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        let readers = cache.interrupted
        return readers.isEmpty ? nil : readers[vertex]
    }

    // The usual pending reader belongs to the direction used for endpoint
    // lookup. The other row only needs a cursor if a predicate or comparator cancels.
    @usableFromInline
    func independentRow(at vertex: VertexDescriptor, incoming: Bool) -> [EdgeDescriptor]? {
        guard let lookup = cache.lookup,
            lookup.usesIncomingRow != incoming, cache.capture != .paired,
            !(Base.self is any UndirectedIncidenceGraph.Type)
        else { return nil }

        let revision = cache.revision
        let saved = interruptedReader(at: vertex)
        // A checked outer view may have interrupted this row even when
        // the next call comes directly through an unchecked inner cache.
        guard saved != nil || lookup.cancellation.enabled else { return nil }
        guard let reader = saved ?? directedRowReader(base, at: vertex, incoming: incoming) else { return nil }
        return readIndependent(reader, at: vertex, revision: revision, cancellation: lookup.cancellation)
    }

    func readIndependent(
        _ reader: IncidenceReader<VertexDescriptor, EdgeDescriptor>,
        at vertex: VertexDescriptor,
        revision: UInt,
        cancellation: GraphCancellation
    ) -> [EdgeDescriptor] {
        let edges = reader(false, cancellation)
        if revision == cache.revision {
            if cancellation.hasRunOut {
                cache.touch(vertex)
                cache.store(reader, at: vertex, in: \.interrupted, revision: revision)
            } else if !cache.interrupted.isEmpty {
                cache.store(nil, at: vertex, in: \.interrupted, revision: revision)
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

extension ForwardingFilterInputs where Base: FilteredRowLookup {
    var lookupView: FilteredGraphView<Base.FilterBase> { base.lookupView }
}

extension ForwardingFilterInputs where Base: IncomingFilter {
    var incomingFilter: FilteredGraphView<Base.Input> { base.incomingFilter }
}

extension ComputedEdgePropertyGraph: ForwardingFilterInputs {}
extension ComputedVertexPropertyGraph: ForwardingFilterInputs {}
extension BipartiteGraphView: ForwardingFilterInputs {}
extension DAGView: ForwardingFilterInputs {}

extension ComputedEdgePropertyGraph: FilteredRowLookup where Base: FilteredRowLookup {}
extension ComputedVertexPropertyGraph: FilteredRowLookup where Base: FilteredRowLookup {}
extension BipartiteGraphView: FilteredRowLookup where Base: FilteredRowLookup {}
extension DAGView: FilteredRowLookup where Base: FilteredRowLookup {}

extension ComputedEdgePropertyGraph: FilterInput where Base: FilterInput {}
extension ComputedVertexPropertyGraph: FilterInput where Base: FilterInput {}
extension BipartiteGraphView: FilterInput where Base: FilterInput {}
extension DAGView: FilterInput where Base: FilterInput {}

extension ComputedEdgePropertyGraph: IncomingFilter where Base: IncomingFilter {}
extension ComputedVertexPropertyGraph: IncomingFilter where Base: IncomingFilter {}
extension BipartiteGraphView: IncomingFilter where Base: IncomingFilter {}
extension DAGView: IncomingFilter where Base: IncomingFilter {}
