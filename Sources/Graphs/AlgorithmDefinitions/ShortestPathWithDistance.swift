/// A goal strategy that returns the chosen path and its distance from the same search.
public protocol ShortestPathWithDistanceAlgorithm<Graph, Distance>: ShortestPathUntilAlgorithm {
    /// The accumulated distance, independent of any heuristic used for ordering.
    associatedtype Distance

    /// Returns both answers for the first matching goal, or nil if no goal is reached.
    func shortestPathWithDistance(
        from source: Graph.VertexDescriptor,
        until isGoal: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> (path: Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>, distance: Distance)?
}

extension IncidenceGraph {
    /// Returns the path and travel distance to a matching vertex in one search.
    public func shortestPathWithDistance<Distance>(
        from source: VertexDescriptor,
        until isGoal: @escaping (VertexDescriptor) -> Bool,
        using algorithm: some ShortestPathWithDistanceAlgorithm<Self, Distance>
    ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Distance)? {
        algorithm.shortestPathWithDistance(from: source, until: isGoal, in: self, observation: nil)
    }
}

extension IncidenceGraph where VertexDescriptor: Equatable {
    /// Returns the chosen path and its distance without reading edge costs again.
    public func shortestPathWithDistance<Distance>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: some ShortestPathWithDistanceAlgorithm<Self, Distance>
    ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Distance)? {
        shortestPathWithDistance(from: source, until: { $0 == destination }, using: algorithm)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Returns a path with the fewest edges and its hop count, or nil if unreachable.
    public func shortestPathWithDistance(
        from source: VertexDescriptor,
        to destination: VertexDescriptor
    ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Int)? {
        shortestPathWithDistance(from: source, to: destination, using: .bfs())
    }

    /// Returns a path to the nearest matching vertex and its hop count.
    public func shortestPathWithDistance(
        from source: VertexDescriptor,
        until isGoal: @escaping (VertexDescriptor) -> Bool
    ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Int)? {
        shortestPathWithDistance(from: source, until: isGoal, using: .bfs())
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// Uses Dijkstra to return a minimum-cost path and its accumulated distance.
        public func shortestPathWithDistance<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Weight.Distance)? {
            shortestPathWithDistance(from: source, to: destination, using: .dijkstra(weight: weight))
        }

        /// Uses Dijkstra to return a minimum-cost path to a matching vertex and its distance.
        public func shortestPathWithDistance<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            until isGoal: @escaping (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, Weight>
        ) -> (path: Path<VertexDescriptor, EdgeDescriptor>, distance: Weight.Distance)? {
            shortestPathWithDistance(from: source, until: isGoal, using: .dijkstra(weight: weight))
        }
    #endif
}

extension ObservedAlgorithm: ShortestPathWithDistanceAlgorithm where Base: ShortestPathWithDistanceAlgorithm {
    /// Forwards both observations to the same search.
    public func shortestPathWithDistance(
        from source: Base.Graph.VertexDescriptor,
        until isGoal: @escaping (Base.Graph.VertexDescriptor) -> Bool,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Event>?
    ) -> (path: Path<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>, distance: Base.Distance)? {
        withObservation(observation) { base, combined in
            base.shortestPathWithDistance(from: source, until: isGoal, in: graph, observation: combined)
        }
    }
}
