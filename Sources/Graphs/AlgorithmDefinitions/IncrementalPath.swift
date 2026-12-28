/// Builds a reusable planner for changing costs and strategy-specific endpoint moves.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public protocol IncrementalPathAlgorithm<Graph>: AlgorithmObserving {
    /// Graph providing stable vertex and edge identities.
    associatedtype Graph: IncidenceGraph
    /// Retained state with the strategy's supported update operations.
    associatedtype Planner
    /// Creates an independent planning session.
    func planner(from start: Graph.VertexDescriptor, to goal: Graph.VertexDescriptor, in graph: Graph, observation: AlgorithmObservation<Event>?) -> Planner
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph {
    /// Starts a planning session. For the built-in planners on a graph with a vertex
    /// list and only outgoing edges, add incoming rows with `indexingIncomingEdges()`.
    ///
    /// For single-pass rows, use `memoized().indexingIncomingEdges()` so the planner
    /// can still read outgoing edges after the index has scanned them. Both built-in
    /// planners require hashable vertex and edge descriptors.
    ///
    /// Make cost and endpoint changes through the returned planner.
    @inlinable
    public func planner<A: IncrementalPathAlgorithm<Self>>(from start: VertexDescriptor, to goal: VertexDescriptor, using strategy: A) -> A.Planner {
        strategy.planner(from: start, to: goal, in: self, observation: nil)
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension ObservedAlgorithm: IncrementalPathAlgorithm where Base: IncrementalPathAlgorithm {
    /// Forwards observations for the lifetime of the planner.
    @inlinable
    public func planner(
        from start: Base.Graph.VertexDescriptor,
        to goal: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Base.Planner {
        base.planner(from: start, to: goal, in: graph, observation: combinedObservation(observation))
    }
}
