/// A minimum spanning tree strategy that can commit to one edge at a time.
public protocol SpanningTreeEdgesAlgorithm<Graph, Weight>: MinimumSpanningTreeAlgorithm {
    /// Returns accepted edges in algorithm order.
    func spanningTreeEdges(in graph: Graph) -> AlgorithmResults<Graph.EdgeDescriptor, Event>
}

#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Yields accepted edges of a minimum spanning forest. An explicit Prim root
    /// limits the result to its own component. Isolated vertices yield no edges.
    @inlinable public func spanningTreeEdges<A: SpanningTreeEdgesAlgorithm<Self, W>, W>(
        using strategy: A
    ) -> AlgorithmResults<EdgeDescriptor, A.Event> {
        strategy.spanningTreeEdges(in: self)
    }
}

extension ObservedAlgorithm: SpanningTreeEdgesAlgorithm where Base: SpanningTreeEdgesAlgorithm {
    /// Forwards strategy observers before sequence observers.
    @inlinable public func spanningTreeEdges(in graph: Base.Graph) -> AlgorithmResults<Base.Graph.EdgeDescriptor, Base.Event> {
        AlgorithmResults { later in
            base.spanningTreeEdges(in: graph).makeIterator(observation: combinedObservation(later))
        }
    }
}
