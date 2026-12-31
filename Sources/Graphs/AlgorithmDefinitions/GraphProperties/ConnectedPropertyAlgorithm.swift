extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Checks if the graph is connected using the specified algorithm.
    ///
    /// - Parameter algorithm: The connected property algorithm to use
    /// - Returns: `true` if the graph is connected, `false` otherwise
    @inlinable
    public func isConnected(
        using algorithm: some ConnectedPropertyAlgorithm<Self>
    ) -> Bool {
        algorithm.isConnected(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Whether breadth-first traversal from the given vertex reaches every listed vertex.
    /// The source must belong to this graph. For weak connectivity, use `isConnected()`.
    @inlinable
    public func canReachAll(from source: VertexDescriptor) -> Bool {
        isConnected(using: .bfs().startingAt(source))
    }

    /// Whether a traversal from `source` reaches every vertex along outgoing edges.
    ///
    /// The source must belong to this graph. An isolated vertex outside the traversal
    /// makes the answer false. A custom traversal can restrict the edges or stop early.
    /// Even on a one-vertex graph, the traversal must visit the root.
    /// Use `isConnected()` to ignore edge direction without choosing a source.
    /// - Complexity: The cost of the traversal and vertex count, plus expected linear
    ///   time in the number of visits. Plain BFS uses O(V) additional space.
    @inlinable
    public func canReachAll(
        from source: VertexDescriptor,
        using traversal: some TraversalAlgorithm<Self>
    ) -> Bool {
        // Only a plain BFS can use the distance scan. Policies, work limits and
        // observers must run through the supplied traversal.
        if let bfs = traversal as? BreadthFirstSearch<Self>, !bfs.hasBudget, bfs.policy == nil, bfs.rows == nil {
            return canReachAll(from: source)
        }
        return isConnected(using: .traversing(using: traversal, startingVertex: source))
    }

    /// Checks weak connectivity, counting the empty graph as connected.
    /// Use `canReachAll(from:using:)` to follow outgoing edges from a chosen vertex.
    ///
    /// - Returns: `true` if the graph is connected, `false` otherwise
    @inlinable
    public func isConnected() -> Bool {
        isConnected(using: .dfs())
    }
}

/// A protocol for connected property algorithms.
public protocol ConnectedPropertyAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Checks if the graph is connected.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional algorithm observation.
    /// - Returns: `true` if the graph is connected, `false` otherwise
    @inlinable
    func isConnected(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool
    /// Checks connectivity among the vertices incident to edges, following edges from an admissible Eulerian start.
    /// The count excludes isolated vertices. A count of zero denotes an edgeless graph.
    func areIncidentVerticesConnected(
        in graph: Graph,
        from start: Graph.VertexDescriptor,
        count: Int,
        observation: AlgorithmObservation<Event>?
    ) -> Bool

}

extension ObservedAlgorithm: ConnectedPropertyAlgorithm
where Base: ConnectedPropertyAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func isConnected(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> Bool {
        withObservation(observation) { base, combined in base.isConnected(in: graph, observation: combined) }
    }
    /// Forwards the rooted connectivity check and combines its observations.
    @inlinable
    public func areIncidentVerticesConnected(
        in graph: Base.Graph,
        from start: Base.Graph.VertexDescriptor,
        count: Int,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Bool {
        withObservation(observation) { base, combined in
            base.areIncidentVerticesConnected(in: graph, from: start, count: count, observation: combined)
        }
    }

}

extension ConnectedPropertyAlgorithm {
    /// Whole-graph connectivity suffices. If that check fails, test the incident vertices from the specified start.
    @inlinable
    public func areIncidentVerticesConnected(
        in graph: Graph,
        from start: Graph.VertexDescriptor,
        count: Int,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        isConnected(in: graph, observation: observation) || graph.reachesIncidentVertices(from: start, count: count)
    }

    /// Checks connectivity without observing algorithm events.
    @inlinable
    public func isConnected(in graph: Graph) -> Bool {
        isConnected(in: graph, observation: nil)
    }
}
