extension IncidenceGraph {
    /// Finds the shortest path between two vertices using the specified algorithm.
    ///
    /// Both endpoints must belong to this graph. Check external IDs with
    /// `contains(vertex:)` when the graph lists its vertices.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The target vertex
    ///   - algorithm: The shortest path algorithm to use
    /// - Returns: The shortest path, or `nil` if no path exists
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPath(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: some ShortestPathAlgorithm<Self>
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        shortestPath(from: source, to: destination, using: algorithm, observation: nil)
    }

    /// Forward the caller's observation when one strategy delegates to another.
    @inlinable
    func shortestPath<Algorithm: ShortestPathAlgorithm<Self>>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: Algorithm,
        observation: AlgorithmObservation<Algorithm.Event>?
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        algorithm.shortestPath(from: source, to: destination, in: self, observation: observation)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Finds the shortest path between two vertices using Dijkstra's algorithm as the default.
        ///
        /// Both endpoints must belong to this graph. A zero-edge path does not
        /// establish that the graph lists the supplied vertex.
        ///
        /// - Important: The weight type cannot hold negative values. Mark weights of a signed type with
        ///   ``CostDefinition/nonnegative(_:)``. For negative edges, use `.bellmanFord(weight:)` on a graph
        ///   with vertex and edge lists. For single-source queries, use
        ///   `graph.shortestPaths(from: a, using: .spfa(weight: weight)).path(to: b, in: graph)`.
        ///
        /// - Parameters:
        ///   - source: The starting vertex
        ///   - destination: The target vertex
        ///   - weight: The cost definition for edge weights
        /// - Returns: The shortest path, or `nil` if no path exists
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestPath<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            shortestPath(from: source, to: destination, using: .dijkstra(weight: weight))
        }
    }
#endif

/// A protocol for shortest path algorithms.
///
/// Shortest path algorithms find the path with minimum total weight between two vertices
/// in a weighted graph. Different algorithms have different characteristics and requirements.
public protocol ShortestPathAlgorithm<Graph>: AlgorithmObserving {
    /// The type of graph this algorithm operates on.
    associatedtype Graph: IncidenceGraph

    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds the shortest path between two vertices.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The target vertex
    ///   - graph: The graph to search
    ///   - observation: An optional algorithm observation
    /// - Returns: The shortest path, or `nil` if no path exists
    func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}

extension ObservedAlgorithm: ShortestPathAlgorithm where Base: ShortestPathAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func shortestPath(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
        withObservation(observation) { base, combined in base.shortestPath(from: source, to: destination, in: graph, observation: combined) }
    }
}

extension ShortestPathAlgorithm {
    /// Finds a shortest path without observing algorithm events.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        shortestPath(from: source, to: destination, in: graph, observation: nil)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns a path with the fewest edges, or nil if the destination is unreachable.
    ///
    /// Both endpoints must belong to this graph. Each edge counts as one step, even
    /// if it carries a weight. Pass `weight:` to minimize a cost instead.
    /// See <doc:GraphConcepts> for checking external IDs before a search.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPath(from source: VertexDescriptor, to destination: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        shortestPath(from: source, to: destination, using: .bfs())
    }
}

extension ShortestPathAlgorithm where Self: KShortestPathsAlgorithm {
    /// Selects the first alternative by requesting one path.
    @inlinable
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        kShortestPaths(from: source, to: destination, k: 1, in: graph, observation: observation).first
    }
}

extension ShortestPathAlgorithm where Self: ShortestPathsForAllPairsAlgorithm {
    /// Computes the entire table for this query. Save the table to reuse it across destinations.
    @inlinable
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        shortestPathsForAllPairs(in: graph, observation: observation)
            .path(from: source, to: destination, in: graph)
    }
}

extension ShortestPathAlgorithm where Self: SingleSourceShortestPathAlgorithm {
    /// Selects a route from the saved predecessor tree, rejecting negative cycles.
    @inlinable
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        shortestPaths(from: source, in: graph, observation: observation)
            .path(from: source, to: destination, in: graph)
    }
}
