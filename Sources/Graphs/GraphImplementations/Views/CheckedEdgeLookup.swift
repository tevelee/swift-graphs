// A filter may reject an unbounded suffix of a row. Check cancellation
// inside its scan even when the caller wrapped an existing view.
private protocol CheckedEdgeLookup: EdgeLookupGraph {
    var checkedLookup: (VertexDescriptor, VertexDescriptor) -> EdgeDescriptor? { get }
}

extension CancellableGraphView where Base: EdgeLookupGraph {
    @usableFromInline
    func lookupEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        func open<G: CheckedEdgeLookup>(_ graph: G) -> EdgeDescriptor? {
            let lookup = graph.checkedLookup as? (VertexDescriptor, VertexDescriptor) -> EdgeDescriptor?
            return lookup?(source, destination)
        }
        // Client indexes own their tie rule and may not expose incidences.
        guard let graph = base as? any CheckedEdgeLookup else { return base.edge(from: source, to: destination) }
        return open(graph)
    }
}

extension CheckedEdgeLookup where Self: FilteredRowLookup {
    var checkedLookup: (VertexDescriptor, VertexDescriptor) -> EdgeDescriptor? {
        lookupView.checkedView().edge
    }
}

extension FilteredGraphView: CheckedEdgeLookup where VertexDescriptor: Equatable {}
extension InducedSubgraph: CheckedEdgeLookup {}
extension SelectedEdges: CheckedEdgeLookup where VertexDescriptor: Equatable {}

extension OrderedIncidences: CheckedEdgeLookup where VertexDescriptor: Equatable {
    fileprivate var checkedLookup: (VertexDescriptor, VertexDescriptor) -> EdgeDescriptor? {
        // Check collection, sorting and the final scan of the sorted array.
        OrderedIncidences<CancellableGraphView<Base>>(base: CancellableGraphView(base: base), sort: sort).edge
    }
}

// Unlike all-matches lookup, a single match keeps the original graph's
// tie order. Swap the query, without scanning the opposite row.
extension ReversedGraphView: CheckedEdgeLookup where Base: CheckedEdgeLookup {
    fileprivate var checkedLookup: (VertexDescriptor, VertexDescriptor) -> EdgeDescriptor? {
        let find = base.checkedLookup
        return { source, destination in find(destination, source) }
    }
}

extension MemoizedGraph: CheckedEdgeLookup where Base: CheckedEdgeLookup {
    fileprivate var checkedLookup: (VertexDescriptor, VertexDescriptor) -> EdgeDescriptor? {
        guard let lookup = cache.lookup else { return base.checkedLookup }
        // Keep the original cursor for a retry without changing the policy
        // of any other caller sharing this cache.
        return { source, destination in
            cachedEdge(from: source, to: destination, using: lookup, cancellation: GraphCancellation(enabled: true))
        }
    }
}

extension ForwardingFilterInputs where Base: CheckedEdgeLookup {
    fileprivate var checkedLookup: (VertexDescriptor, VertexDescriptor) -> EdgeDescriptor? { base.checkedLookup }
}

extension ComputedVertexPropertyGraph: CheckedEdgeLookup where Base: CheckedEdgeLookup {}
extension ComputedEdgePropertyGraph: CheckedEdgeLookup where Base: CheckedEdgeLookup {}
extension DAGView: CheckedEdgeLookup where Base: CheckedEdgeLookup {}
extension BipartiteGraphView: CheckedEdgeLookup where Base: CheckedEdgeLookup {}
extension IncomingEdgeIndex: CheckedEdgeLookup where Base: CheckedEdgeLookup {
    fileprivate var checkedLookup: (VertexDescriptor, VertexDescriptor) -> EdgeDescriptor? { base.checkedLookup }
}
