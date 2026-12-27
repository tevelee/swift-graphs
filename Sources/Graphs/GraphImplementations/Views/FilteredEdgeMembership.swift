// A membership lookup gives us the query, not the stored value. Only use
// it as predicate input when equality covers every field the filter can read.
@usableFromInline
protocol InterchangeableEdgeDescriptor: Equatable {}

extension Int: InterchangeableEdgeDescriptor {}
extension SimpleEdge: InterchangeableEdgeDescriptor where Vertex == Int {}
extension UndirectedGraphView.EdgeDescriptor: InterchangeableEdgeDescriptor where Base.EdgeDescriptor: InterchangeableEdgeDescriptor {}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension GridGraph.Edge: InterchangeableEdgeDescriptor {}
#endif

extension FilteredGraphView.Edges {
    // A projected or retained listing can have different members from
    // the base graph, in particular when a filter splits a pair.
    @inlinable
    public func _customContainsEquatableElement(_ edge: Base.EdgeDescriptor) -> Bool? {
        let cancellation = GraphCancellation(Base.self)
        guard !cancellation.hasRunOut else { return false }
        guard Base.EdgeDescriptor.self is any InterchangeableEdgeDescriptor.Type, let baseEdges else { return nil }
        let present = baseEdges._customContainsEquatableElement(edge)
        guard !cancellation.hasRunOut else { return false }
        return present.map { $0 && predicate(edge) && !cancellation.hasRunOut }
    }
}
