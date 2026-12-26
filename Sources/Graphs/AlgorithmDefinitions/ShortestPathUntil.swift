extension IncidenceGraph {
    /// Finds the shortest path from source until a condition is met.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - condition: A closure that determines when to stop searching
    ///   - algorithm: The shortest path algorithm to use
    /// - Returns: The shortest path to a closest vertex satisfying the condition, or `nil` if none exists
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPath(
        from source: VertexDescriptor,
        until condition: @escaping (VertexDescriptor) -> Bool,
        using algorithm: some ShortestPathUntilAlgorithm<Self>
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        algorithm.shortestPath(from: source, until: condition, in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Finds the shortest path from source until a condition is met using Dijkstra's algorithm as the default.
        /// This is useful for finding paths to the first vertex that satisfies a condition.
        ///
        /// - Parameters:
        ///   - source: The starting vertex
        ///   - condition: A closure that determines when to stop searching
        ///   - weight: The cost definition for edge weights
        /// - Returns: The shortest path to the first vertex satisfying the condition, or `nil` if none exists
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestPath<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            until condition: @escaping (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            shortestPath(from: source, until: condition, using: .dijkstra(weight: weight))
        }
    }
#endif

/// A protocol for shortest path algorithms that search until a condition is met.
///
/// These algorithms find a shortest path to a matching vertex. Settling searches can
/// stop on the first match. Signed searches must compare final distances.
/// Since condition-based search is strictly more general than point-to-point search,
/// this protocol inherits from ``ShortestPathAlgorithm`` and provides a default
/// `from:to:` implementation that delegates to `from:until:`.
public protocol ShortestPathUntilAlgorithm<Graph>: ShortestPathAlgorithm {
    /// Finds the shortest path from source until a condition is met.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - condition: A closure that determines when to stop searching
    ///   - graph: The graph to search
    ///   - observation: An optional algorithm observation
    /// - Returns: The shortest path to the first vertex satisfying the condition, or `nil` if none exists
    func shortestPath(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}

// Default implementation: from:to: delegates to until:
extension ShortestPathUntilAlgorithm where Graph.VertexDescriptor: Equatable {
    /// Default implementation that delegates to the condition-based search.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The target vertex
    ///   - graph: The graph to search
    ///   - observation: An optional algorithm observation
    /// - Returns: The shortest path, or `nil` if no path exists
    @inlinable
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>? = nil
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        shortestPath(from: source, until: { $0 == destination }, in: graph, observation: observation)
    }
}

extension ObservedAlgorithm: ShortestPathUntilAlgorithm
where Base: ShortestPathUntilAlgorithm {
    @inlinable
    public func shortestPath(
        from source: Base.Graph.VertexDescriptor,
        until condition: @escaping (Base.Graph.VertexDescriptor) -> Bool,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
        withObservation(observation) { base, combined in base.shortestPath(from: source, until: condition, in: graph, observation: combined) }
    }
}

extension ShortestPathUntilAlgorithm {
    /// Finds a shortest path to a matching vertex without observing algorithm events.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        shortestPath(from: source, until: condition, in: graph, observation: nil)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns a path with the fewest edges to the first goal in breadth-first order, or nil if none is reachable.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPath(from source: VertexDescriptor, until isGoal: @escaping (VertexDescriptor) -> Bool) -> GraphPath<VertexDescriptor, EdgeDescriptor>?
    {
        shortestPath(from: source, until: isGoal, using: .bfs())
    }
}

extension ShortestPathUntilAlgorithm where Self: SingleSourceShortestPathAlgorithm {
    /// Compares final labels after a complete search. An unfinished row can omit a closer goal.
    @inlinable
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        guard let goal = closestGoal(from: source, until: condition, in: graph, observation: observation) else { return nil }
        return goal.row.path(from: source, to: goal.vertex, in: graph)
    }
}
