/// One optimal trade-off, with costs in the same order as the requested objectives.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public typealias ParetoPath<Vertex, Edge, Distance> = ParetoRoute<Vertex, Edge, [Distance]>
/// A route with caller-defined objective values.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public struct ParetoRoute<Vertex, Edge, Costs> {
    /// A representative route for this cost vector.
    public let path: GraphPath<Vertex, Edge>
    /// Accumulated costs to minimize.
    public let costs: Costs

    /// Pairs a route with its nondominated costs.
    @inlinable
    public init(path: GraphPath<Vertex, Edge>, costs: Costs) {
        self.path = path
        self.costs = costs
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension ParetoRoute: Sendable where Vertex: Sendable, Edge: Sendable, Costs: Sendable {}

/// A lazy search for nondominated routes with a typed cost for each label.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public protocol ParetoRouteAlgorithm<Graph, Costs>: AlgorithmObserving {
    /// Graph on which the routes are computed.
    associatedtype Graph: IncidenceGraph
    /// The accumulated objectives of a route. Vector strategies use `[Distance]`.
    associatedtype Costs
    /// Creates a fresh sequence of trade-offs.
    func paretoPaths(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> AlgorithmResults<ParetoRoute<Graph.VertexDescriptor, Graph.EdgeDescriptor, Costs>, Event>
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph {
    /// Enumerates trade-offs. A route is dominated if another is no worse on
    /// every objective and strictly better on at least one.
    @inlinable
    public func paretoPaths<A: ParetoRouteAlgorithm>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using strategy: A
    )
        -> AlgorithmResults<ParetoRoute<VertexDescriptor, EdgeDescriptor, A.Costs>, A.Event> where A.Graph == Self
    {
        strategy.paretoPaths(from: source, to: destination, in: self)
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension ObservedAlgorithm: ParetoRouteAlgorithm where Base: ParetoRouteAlgorithm {
    /// Forwards strategy observers before sequence observers.
    @inlinable
    public func paretoPaths(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        in graph: Base.Graph
    ) -> AlgorithmResults<ParetoRoute<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Costs>, Base.Event> {
        AlgorithmResults { later in
            base.paretoPaths(from: source, to: destination, in: graph).makeIterator(observation: combinedObservation(later))
        }
    }
}
