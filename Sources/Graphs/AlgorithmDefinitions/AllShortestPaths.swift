/// A protocol for algorithms that find all shortest paths with the same minimum cost.
///
/// Unlike k-shortest paths algorithms that return paths with potentially different costs,
/// all-shortest-paths algorithms return only paths that share the optimal (minimum) cost.
/// This is useful when there are multiple equally-optimal paths in a graph.
public protocol AllShortestPathsAlgorithm<Graph, Weight>: AlgorithmObserving {
    /// The type of graph this algorithm operates on.
    associatedtype Graph: IncidenceGraph

    /// The type used for edge weights.
    associatedtype Weight: AdditiveArithmetic & Comparable

    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds all shortest paths between two vertices.
    ///
    /// Returns all paths from source to destination that have the minimum total cost.
    /// If multiple paths exist with the same optimal cost, all are returned.
    /// If no path exists, returns an empty array.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The target vertex
    ///   - graph: The graph to search
    ///   - observation: An optional algorithm observation
    /// - Returns: An array of all shortest paths (may be empty if no path exists)
    func allShortestPaths(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>]
}

/// A protocol for algorithms that find all shortest paths until a condition is met.
///
/// Unlike k-shortest paths algorithms that return paths with potentially different costs,
/// all-shortest-paths algorithms return only paths that share the optimal (minimum) cost.
/// Since condition-based search is strictly more general than point-to-point search,
/// this protocol inherits from ``AllShortestPathsAlgorithm`` and provides a default
/// `from:to:` implementation that delegates to `from:until:`.
public protocol AllShortestPathsUntilAlgorithm<Graph, Weight>: AllShortestPathsAlgorithm {
    /// Finds all shortest paths from source until a condition is met.
    ///
    /// Returns all paths from source to vertices that satisfy the condition and have the minimum total cost.
    /// If multiple paths exist with the same optimal cost, all are returned.
    /// If no path exists, returns an empty array.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - condition: A closure that determines when to stop searching
    ///   - graph: The graph to search
    ///   - observation: An optional algorithm observation
    /// - Returns: An array of all shortest paths (may be empty if no path exists)
    func allShortestPaths(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>]
}

// Default implementation: from:to: delegates to until:
extension AllShortestPathsUntilAlgorithm where Graph.VertexDescriptor: Equatable {
    /// Default implementation that delegates to the condition-based search.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The target vertex
    ///   - graph: The graph to search
    ///   - observation: An optional algorithm observation
    /// - Returns: An array of all shortest paths (may be empty if no path exists)
    @inlinable
    public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>? = nil
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        allShortestPaths(from: source, until: { $0 == destination }, in: graph, observation: observation)
    }
}

extension IncidenceGraph {
    /// Finds all shortest paths from source until a condition is met using the specified algorithm.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - condition: A closure that determines when to stop searching
    ///   - algorithm: The all shortest paths until algorithm to use
    /// - Returns: An array of all paths with the minimum cost
    @inlinable
    public func allShortestPaths<Weight: AdditiveArithmetic & Comparable>(
        from source: VertexDescriptor,
        until condition: @escaping (VertexDescriptor) -> Bool,
        using algorithm: some AllShortestPathsUntilAlgorithm<Self, Weight>
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] {
        algorithm.allShortestPaths(from: source, until: condition, in: self, observation: nil)
    }

    /// Finds all shortest paths between two vertices using the specified algorithm.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The target vertex
    ///   - algorithm: The all shortest paths algorithm to use
    /// - Returns: An array of all paths with the minimum cost
    @inlinable
    public func allShortestPaths<Weight: AdditiveArithmetic & Comparable>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: some AllShortestPathsAlgorithm<Self, Weight>
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] {
        algorithm.allShortestPaths(from: source, to: destination, in: self, observation: nil)
    }
}

// MARK: - Default Implementations

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns every minimum-hop path to every matching vertex on the nearest BFS level.
    ///
    /// Each edge counts as one hop, even if it carries a weight. Parallel edges
    /// count as distinct choices. The number of paths can be exponential.
    @inlinable
    public func allShortestPaths(
        from source: VertexDescriptor,
        until condition: @escaping (VertexDescriptor) -> Bool
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] {
        allShortestPaths(from: source, until: condition, using: .bfs().recordingAllPredecessors())
    }

    /// Returns every minimum-hop path. Parallel edges count as distinct choices.
    ///
    /// The output can be exponential. Use `shortestPathCount` to count ties
    /// or `shortestPathSequence` to consume paths incrementally.
    @inlinable
    public func allShortestPaths(
        from source: VertexDescriptor,
        to destination: VertexDescriptor
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] {
        allShortestPaths(from: source, to: destination, using: .bfs().recordingAllPredecessors())
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Finds all shortest paths from source until a condition is met using backtracking Dijkstra's algorithm as the default.
        /// This algorithm finds all paths that have the same minimum cost.
        ///
        /// - Parameters:
        ///   - source: The starting vertex
        ///   - condition: A closure that determines when to stop searching
        ///   - weight: The cost definition for edge weights
        /// - Returns: An array of all paths with the minimum cost
        @inlinable
        public func allShortestPaths<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            until condition: @escaping (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, Weight>
        ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] {
            allShortestPaths(from: source, until: condition, using: .backtrackingDijkstra(weight: weight))
        }

        /// Finds all shortest paths between two vertices using backtracking Dijkstra's algorithm as the default.
        /// This algorithm finds all paths that have the same minimum cost.
        ///
        /// - Parameters:
        ///   - source: The starting vertex
        ///   - destination: The target vertex
        ///   - weight: The cost definition for edge weights
        /// - Returns: An array of all paths with the minimum cost
        @inlinable
        public func allShortestPaths<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] {
            allShortestPaths(from: source, to: destination, using: .backtrackingDijkstra(weight: weight))
        }
    }
#endif

extension ObservedAlgorithm: AllShortestPathsUntilAlgorithm
where Base: AllShortestPathsUntilAlgorithm {
    @inlinable
    public func allShortestPaths(
        from source: Base.Graph.VertexDescriptor,
        until condition: @escaping (Base.Graph.VertexDescriptor) -> Bool,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> [GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>] {
        withObservation(observation) { base, combined in base.allShortestPaths(from: source, until: condition, in: graph, observation: combined) }
    }
}

extension ObservedAlgorithm: AllShortestPathsAlgorithm
where Base: AllShortestPathsAlgorithm {
    // swift-format-ignore
    #if compiler(>=6.2) && compiler(<6.3)
        // Swift 6.2 needs a distinct witness name to reconstruct observed results in debug builds.
        @_spi(Swift62)
        @_implements(AllShortestPathsAlgorithm, Weight)
        public typealias AllShortestPathsWeight = Base.Weight
    #endif
    public typealias Weight = Base.Weight

    @inlinable
    public func allShortestPaths(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> [GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>] {
        withObservation(observation) { base, combined in base.allShortestPaths(from: source, to: destination, in: graph, observation: combined) }
    }
}

extension AllShortestPathsAlgorithm {
    /// Finds all shortest paths without observing algorithm events.
    @inlinable
    public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        allShortestPaths(from: source, to: destination, in: graph, observation: nil)
    }
}

extension AllShortestPathsUntilAlgorithm {
    /// Finds all shortest paths to matching vertices without observing algorithm events.
    @inlinable
    public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        allShortestPaths(from: source, until: condition, in: graph, observation: nil)
    }
}

/// A strategy that can finish one optimal distance level and reconstruct tied routes on demand.
public protocol ShortestPathSequenceAlgorithm<Graph, Weight>: AllShortestPathsAlgorithm {
    /// Returns a fresh sequence of minimum-cost routes for the given endpoints.
    func shortestPathSequence(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> AlgorithmResults<GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>, Event>
}

extension IncidenceGraph {
    /// Finds the optimal predecessors on the first request and yields one simple path at a time.
    /// An interrupted search cannot certify all ties and yields no routes.
    @inlinable public func shortestPathSequence<A: ShortestPathSequenceAlgorithm<Self, W>, W>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using strategy: A
    ) -> AlgorithmResults<GraphPath<VertexDescriptor, EdgeDescriptor>, A.Event> {
        strategy.shortestPathSequence(from: source, to: destination, in: self)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Yields minimum-hop paths one at a time, counting parallel edges separately.
    /// Each iterator starts BFS on its first request and finishes the destination's
    /// level before reconstructing paths. Stored edge values do not affect the search.
    @inlinable
    public func shortestPathSequence(
        from source: VertexDescriptor,
        to destination: VertexDescriptor
    ) -> AlgorithmResults<GraphPath<VertexDescriptor, EdgeDescriptor>, BreadthFirstSearch<Self>.Event> {
        shortestPathSequence(from: source, to: destination, using: .bfs().recordingAllPredecessors())
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Yields minimum-cost simple paths one at a time for nonnegative edge weights.
        /// Each iterator starts Dijkstra on its first request and finishes the destination's
        /// cost level, including zero-cost ties, before reconstructing paths.
        @inlinable
        public func shortestPathSequence<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> AlgorithmResults<GraphPath<VertexDescriptor, EdgeDescriptor>, BacktrackingDijkstra<Self, Weight>.Event> {
            shortestPathSequence(from: source, to: destination, using: .backtrackingDijkstra(weight: weight))
        }
    }
#endif

extension ObservedAlgorithm: ShortestPathSequenceAlgorithm where Base: ShortestPathSequenceAlgorithm {
    /// Forwards both strategy and sequence observers.
    @inlinable public func shortestPathSequence(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        in graph: Base.Graph
    ) -> AlgorithmResults<GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>, Base.Event> {
        AlgorithmResults { later in
            base.shortestPathSequence(from: source, to: destination, in: graph).makeIterator(observation: combinedObservation(later))
        }
    }
}
