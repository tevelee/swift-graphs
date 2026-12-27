/// One complete route and the current guarantee on its cost.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public struct PathSolution<Vertex, Edge, Distance> {
    /// A feasible route to the goal.
    public let path: GraphPath<Vertex, Edge>
    /// Cost of this route.
    public let cost: Distance
    /// The route costs at most this factor times the optimum under the strategy's assumptions.
    public let bound: Int
    /// Whether optimality has been proved.
    @inlinable public var isOptimal: Bool { bound == 1 }

    /// Records a solution with an integer bound of at least one.
    @inlinable
    public init(path: GraphPath<Vertex, Edge>, cost: Distance, bound: Int) {
        precondition(bound >= 1)
        self.path = path
        self.cost = cost
        self.bound = bound
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension PathSolution: Sendable where Vertex: Sendable, Edge: Sendable, Distance: Sendable {}

/// A strategy that progressively improves or certifies a feasible route.
#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
public protocol AnytimePathAlgorithm<Graph, Distance>: AlgorithmObserving {
    /// Graph providing incidences.
    associatedtype Graph: IncidenceGraph
    /// Accumulated route cost.
    associatedtype Distance
    /// Returns solutions in nonincreasing cost order.
    func pathSolutions(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> AlgorithmResults<PathSolution<Graph.VertexDescriptor, Graph.EdgeDescriptor, Distance>, Event>
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph {
    /// Keep the iterator to continue improving a route. The last solution can
    /// repeat the previous route with a stronger guarantee.
    @inlinable
    public func pathSolutions<A: AnytimePathAlgorithm>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using strategy: A
    )
        -> AlgorithmResults<PathSolution<VertexDescriptor, EdgeDescriptor, A.Distance>, A.Event> where A.Graph == Self
    {
        strategy.pathSolutions(from: source, to: destination, in: self)
    }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
    @available(*, unavailable, message: "Enable the \"Routing\" trait of swift-graphs in Package.swift.")
#endif
extension ObservedAlgorithm: AnytimePathAlgorithm where Base: AnytimePathAlgorithm {
    // swift-format-ignore
    #if GRAPHS_USES_TRAITS && !GRAPHS_ROUTING
        // Keep the witness distinct from the Distance of observed shortest paths.
        @_implements(AnytimePathAlgorithm, Distance)
        public typealias SolutionDistance = Base.Distance
    #endif

    /// Forwards strategy observers before sequence observers.
    @inlinable
    public func pathSolutions(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        in graph: Base.Graph
    ) -> AlgorithmResults<PathSolution<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Distance>, Base.Event> {
        AlgorithmResults { later in
            base.pathSolutions(from: source, to: destination, in: graph).makeIterator(observation: combinedObservation(later))
        }
    }
}
