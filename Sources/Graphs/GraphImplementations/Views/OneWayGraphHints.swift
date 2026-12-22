// A graph that lists only outgoing edges, such as an `InlineGraph`, cannot be followed backward until its incoming edges are indexed.
// Without these declarations the compiler reports a missing member or protocol, which does not say what to do.
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    @available(*, unavailable, message: "This graph lists only outgoing edges. Call 'indexingIncomingEdges()' first.")
    public func reversed() -> ReversedGraphView<IncomingEdgeIndex<Self>> {
        fatalError("unavailable")
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
    @available(*, unavailable, message: "This graph lists only outgoing edges. Call 'indexingIncomingEdges()' first.")
    public func undirected() -> UndirectedGraphView<IncomingEdgeIndex<Self>> {
        fatalError("unavailable")
    }
}
