/// Computes the cost of reaching a goal from a single source.
public protocol ShortestDistanceAlgorithm<Graph, Distance>: AlgorithmObserving {
    /// The graph searched by this strategy.
    associatedtype Graph: IncidenceGraph
    /// The cost of reaching a goal.
    associatedtype Distance

    /// Returns the minimum cost to a vertex satisfying the predicate, or nil if no goal is reachable.
    func shortestDistance(
        from source: Graph.VertexDescriptor,
        until isGoal: (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Distance?
}

extension IncidenceGraph {
    /// Returns the minimum cost to any reachable vertex satisfying the predicate.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistance<Distance>(
        from source: VertexDescriptor,
        until isGoal: (VertexDescriptor) -> Bool,
        using algorithm: some ShortestDistanceAlgorithm<Self, Distance>
    ) -> Distance? {
        algorithm.shortestDistance(from: source, until: isGoal, in: self, observation: nil)
    }
}

extension IncidenceGraph where VertexDescriptor: Equatable {
    /// Returns the minimum cost to the destination, or nil if it is unreachable.
    ///
    /// Both endpoints must belong to this graph. See <doc:GraphConcepts> for checking external IDs.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestDistance<Distance>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: some ShortestDistanceAlgorithm<Self, Distance>
    ) -> Distance? {
        shortestDistance(from: source, until: { $0 == destination }, using: algorithm)
    }
}

extension ObservedAlgorithm: ShortestDistanceAlgorithm where Base: ShortestDistanceAlgorithm {
    // swift-format-ignore
    /// The cost of reaching a goal with the observed strategy.
    /// Generic callers can use `ShortestDistanceAlgorithm.Distance`.
    @_implements(ShortestDistanceAlgorithm, Distance)
    public typealias GoalDistance = Base.Distance

    /// Searches with both the attached and caller-supplied observations.
    @inlinable
    public func shortestDistance(
        from source: Base.Graph.VertexDescriptor,
        until isGoal: (Base.Graph.VertexDescriptor) -> Bool,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Base.Distance? {
        withObservation(observation) { base, combined in base.shortestDistance(from: source, until: isGoal, in: graph, observation: combined) }
    }
}

extension ShortestDistanceAlgorithm where Self: SingleSourceShortestPathAlgorithm, Distance == Weight {
    /// Returns the least finite distance among matching vertices after all relaxations.
    /// An incomplete row or reachable negative cycle cannot establish the closest goal.
    @inlinable
    public func shortestDistance(
        from source: Graph.VertexDescriptor,
        until isGoal: (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Distance? {
        closestGoal(from: source, until: isGoal, in: graph, observation: observation)?.distance
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Returns the minimum cost to the destination using Dijkstra, or nil if no distance was settled.
        ///
        /// Both endpoints must belong to this graph. See <doc:GraphConcepts> for checking external IDs.
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestDistance<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? {
            shortestDistance(from: source, to: destination, using: .dijkstra(weight: weight))
        }

        /// Returns the minimum cost from any of the sources to the destination.
        ///
        /// Dijkstra starts each distinct source at zero and stops when the destination settles.
        /// Returns nil for empty sources or an unreachable destination. Use
        /// `shortestPath(fromAnyOf:to:weight:)` to also identify the winning source.
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestDistance<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? {
            shortestDistance(fromAnyOf: sources, to: destination, using: .dijkstra(weight: weight))
        }

        /// Returns the minimum cost from any source to a matching vertex using Dijkstra.
        /// Returns nil for empty sources or if no match settles.
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestDistance<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            until isGoal: (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? {
            shortestDistance(fromAnyOf: sources, until: isGoal, using: .dijkstra(weight: weight))
        }

        /// Returns the minimum cost to the nearest vertex satisfying the predicate using Dijkstra, or nil if none was settled.
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestDistance<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            until isGoal: (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? {
            shortestDistance(from: source, until: isGoal, using: .dijkstra(weight: weight))
        }
    }
#endif
