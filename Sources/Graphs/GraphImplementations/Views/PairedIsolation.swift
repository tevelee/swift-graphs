// An undirected row and its opposite share their input. A filter may
// keep either orientation. Isolation needs only one surviving incidence.
private protocol PairedIsolation: BidirectionalGraph {
    func isolated(at vertex: VertexDescriptor, checking policy: GraphCancellation) -> Bool
}

extension BidirectionalGraph {
    @usableFromInline
    func pairedIsolation(at vertex: VertexDescriptor, checking policy: GraphCancellation) -> Bool? {
        func check<G: PairedIsolation>(_ graph: G) -> Bool? {
            guard let key = vertex as? G.VertexDescriptor else { return nil }
            return graph.isolated(at: key, checking: policy)
        }
        guard let graph = self as? any PairedIsolation else { return nil }
        return check(graph)
    }
}

extension FilteredGraphView: PairedIsolation where Base: ReversibleIncidenceRows {
    fileprivate func isolated(at vertex: VertexDescriptor, checking policy: GraphCancellation) -> Bool {
        if policy.enabled && !cancellation.enabled {
            return checkedView().scanForIsolation(at: vertex)
        }
        return scanForIsolation(at: vertex)
    }

    private func scanForIsolation(at vertex: VertexDescriptor) -> Bool {
        // Use the ordinary cursor so a hidden source never opens its row
        // and a prior symmetry check can supply a retained prefix.
        var row = outgoingEdges(of: vertex).makeIterator()
        func keepsEitherDirection(_ edge: EdgeDescriptor) -> Bool {
            includeEdge(edge) || (!cancellation.hasRunOut && filtersEdges && includeEdge(edge.opposite))
        }
        while let edge = row.nextInput() {
            // Both directions have the same neighbor. Test it once, after
            // the complete edge predicate accepts one of the directions.
            if OutgoingEdges.accepts(edge, in: base, edgeOk: keepsEitherDirection, vertexOk: remainingVertexRule, cancellation: cancellation) {
                return false
            }
        }
        return !cancellation.hasRunOut
    }
}

// Reversing or ordering the row cannot change whether a neighbor exists.
private protocol ForwardingIsolation: PairedIsolation {
    associatedtype Base: PairedIsolation where Base.VertexDescriptor == VertexDescriptor
    var base: Base { get }
}

extension ForwardingIsolation {
    fileprivate func isolated(at vertex: VertexDescriptor, checking policy: GraphCancellation) -> Bool {
        base.isolated(at: vertex, checking: policy)
    }
}

extension ReversedGraphView: ForwardingIsolation, PairedIsolation where Base: PairedIsolation {}
extension OrderedIncidences: ForwardingIsolation, PairedIsolation where Base: PairedIsolation {}
extension ComputedEdgePropertyGraph: ForwardingIsolation, PairedIsolation where Base: PairedIsolation {}
extension ComputedVertexPropertyGraph: ForwardingIsolation, PairedIsolation where Base: PairedIsolation {}
extension CancellableGraphView: ForwardingIsolation, PairedIsolation where Base: PairedIsolation {}
