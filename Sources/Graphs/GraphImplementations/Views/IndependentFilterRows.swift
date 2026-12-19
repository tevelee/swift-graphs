// A directed filter reads a different producer on each side. Apply its
// predicates to the reversed input without changing the order of either row.
extension ReversedGraphView: FilterInput where Base: BidirectionalGraph & FilterInput, Base.FilterBase: BidirectionalGraph {
    var lookupView: FilteredGraphView<ReversedGraphView<Base.FilterBase>> {
        let filter = base.lookupView
        var result = filter.base.reversed().filtered(includeVertex: filter.includeVertex, includeEdge: filter.includeEdge)
        result.rowValidatesEndpoints = filter.rowValidatesEndpoints
        return result
    }
}

extension MemoizedGraph {
    // The usual pending reader belongs to the direction used for endpoint
    // lookup. The other row only needs a cursor if its predicate cancels.
    @usableFromInline
    func independentRow(at vertex: VertexDescriptor, incoming: Bool) -> [EdgeDescriptor]? {
        guard let lookup = cache.lookup, lookup.isLazy, lookup.cancellation.enabled,
            lookup.usesIncomingRow != incoming, cache.capture != .paired,
            !(Base.self is any UndirectedIncidenceGraph.Type)
        else { return nil }

        typealias Reader = IncidenceReader<VertexDescriptor, EdgeDescriptor>
        func open<F: FilterInput>(_ filter: F) -> Reader? {
            guard let key = vertex as? F.VertexDescriptor else { return nil }
            return filter.lookupView.directedReader(at: key) as? Reader
        }
        func makeReader<G: BidirectionalGraph>(_ graph: G) -> Reader? {
            if incoming {
                guard let reversed = graph.reversed() as? any FilterInput else { return nil }
                return open(reversed)
            }
            guard let filter = graph as? any FilterInput else { return nil }
            return open(filter)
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
