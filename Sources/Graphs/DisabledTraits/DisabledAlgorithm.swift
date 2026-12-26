// Declarations for parts of the package whose trait is not enabled.
//
// Without them, the compiler says that `.dinic` is not a member of `MaximumFlowAlgorithm`, which looks like a typing error.
// Each one repeats the signature of the real declaration, and names the trait to enable in its error message.
// TraitMessagesTests compiles the same calls against both, so it fails to build when the signatures differ.

#if GRAPHS_USES_TRAITS
    /// Stands in for the algorithms of traits that are not enabled. It cannot be created.
    public struct DisabledAlgorithm<Graph, Value>: AlgorithmObserving {
        public typealias Event = Never
        /// The weight type of the strategy it stands in for.
        public typealias Weight = Value

        private init() {}
    }

    // Keep unavailable overloads visible to the type checker without linking
    // a trap for each one. The underscored spelling also works on Swift 6.2,
    // the first compiler that supports package traits. Keep witnesses callable.
    @usableFromInline
    func disabledTrait() -> Never { fatalError("This declaration belongs to a trait that is not enabled.") }
#endif

#if GRAPHS_USES_TRAITS && (!GRAPHS_PATHFINDING || !GRAPHS_CONNECTIVITY || !GRAPHS_ROUTING)
    // The disabled factories for ordinary paths, DAGs and timetables share this conformance.
    extension DisabledAlgorithm: ShortestPathAlgorithm, ShortestPathUntilAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Equatable {
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }
    }
#endif

#if GRAPHS_USES_TRAITS && (!GRAPHS_PATHFINDING || !GRAPHS_CONNECTIVITY)
    // Pathfinding factories and the topological distance pass share this conformance.
    extension DisabledAlgorithm: ShortestDistanceAlgorithm, ShortestDistancesAlgorithm where Graph: IncidenceGraph {
        public typealias Distance = Value

        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> Value? { disabledTrait() }

        public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Value?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Never>?
        ) -> Bool { disabledTrait() }
    }
#endif
