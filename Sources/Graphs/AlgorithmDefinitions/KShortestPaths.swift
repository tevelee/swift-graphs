/// A protocol for algorithms that find k shortest paths.
public protocol KShortestPathsAlgorithm<Graph, Weight>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph
    /// The weight type for edge costs.
    associatedtype Weight: AdditiveArithmetic & Comparable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds the k shortest paths from source to destination.
    ///
    /// - Parameters:
    ///   - source: The source vertex
    ///   - destination: The destination vertex
    ///   - k: The number of shortest paths to find
    ///   - graph: The graph to search in
    ///   - observation: An optional algorithm observation.
    /// - Returns: An array of the k shortest paths, ordered by cost
    func kShortestPaths(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        k: Int,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>]
}

extension IncidenceGraph {
    /// Finds up to `k` paths, cheapest first. The Pathfinding trait provides
    /// `.yen(weight:)` for nonnegative costs and hashable vertex and edge descriptors.
    @inlinable
    public func kShortestPaths<Weight: AdditiveArithmetic & Comparable>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        k: Int,
        using algorithm: some KShortestPathsAlgorithm<Self, Weight>
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] {
        kShortestPaths(from: source, to: destination, k: k, using: algorithm, observation: nil)
    }

    @inlinable
    func kShortestPaths<Algorithm: KShortestPathsAlgorithm>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        k: Int,
        using algorithm: Algorithm,
        observation: AlgorithmObservation<Algorithm.Event>?
    ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] where Algorithm.Graph == Self {
        algorithm.kShortestPaths(from: source, to: destination, k: k, in: self, observation: observation)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        /// Finds the k shortest paths using Yen's algorithm as the default.
        /// This is the most commonly used algorithm for finding k shortest paths.
        @inlinable
        public func kShortestPaths<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            k: Int,
            weight: CostDefinition<Self, Weight>
        ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] {
            kShortestPaths(from: source, to: destination, k: k, using: .yen(weight: weight))
        }
    }
#endif

extension ObservedAlgorithm: KShortestPathsAlgorithm where Base: KShortestPathsAlgorithm {
    // swift-format-ignore
    #if compiler(>=6.2) && compiler(<6.3)
        // Swift 6.2 needs a distinct witness name to reconstruct observed results in debug builds.
        @_spi(Swift62)
        @_implements(KShortestPathsAlgorithm, Weight)
        public typealias KShortestPathsWeight = Base.Weight
    #endif
    public typealias Graph = Base.Graph
    public typealias Weight = Base.Weight

    @inlinable
    public func kShortestPaths(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        k: Int,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> [GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>] {
        withObservation(observation) { base, combined in base.kShortestPaths(from: source, to: destination, k: k, in: graph, observation: combined) }
    }
}

extension KShortestPathsAlgorithm {
    /// Finds the k shortest paths without observing algorithm events.
    @inlinable
    public func kShortestPaths(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        k: Int,
        in graph: Graph
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        kShortestPaths(from: source, to: destination, k: k, in: graph, observation: nil)
    }
}
