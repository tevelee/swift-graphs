/// Counts minimum-cost routes without enumerating paths.
public protocol ShortestPathCountAlgorithm<Graph>: AlgorithmObserving {
    /// The graph on which routes are counted.
    associatedtype Graph: IncidenceGraph
    /// Returns zero if unreachable and nil if the count cannot be determined.
    func shortestPathCount<Count: Numeric>(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        as type: Count.Type,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Count?
}

extension ShortestPathCountAlgorithm {
    /// Counts minimum-cost routes using this strategy and its configured observers.
    /// The count defaults to Int. BFS returns nil for an interrupted search or
    /// a destination count outside the requested fixed-width integer range.
    @inlinable
    public func shortestPathCount<Count: Numeric>(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        as type: Count.Type = Int.self,
        in graph: Graph
    ) -> Count? {
        shortestPathCount(from: source, to: destination, as: type, in: graph, observation: nil)
    }
}

extension ObservedAlgorithm: ShortestPathCountAlgorithm where Base: ShortestPathCountAlgorithm {
    /// Forwards the count and both observations to the wrapped strategy.
    @inlinable
    public func shortestPathCount<Count: Numeric>(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        as type: Count.Type,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Count? {
        withObservation(observation) { base, combined in
            base.shortestPathCount(from: source, to: destination, as: type, in: graph, observation: combined)
        }
    }
}

extension IncidenceGraph {
    /// Counts shortest paths with the supplied strategy. BFS returns nil if the
    /// requested fixed-width integer type cannot represent the destination's count.
    ///
    /// Both endpoints must belong to this graph. See <doc:GraphConcepts> for checking external IDs.
    @inlinable
    public func shortestPathCount<Count: Numeric>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        as type: Count.Type = Int.self,
        using strategy: some ShortestPathCountAlgorithm<Self>
    ) -> Count? {
        strategy.shortestPathCount(from: source, to: destination, as: type, in: self)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Counts minimum-hop paths using BFS. Parallel edges count separately.
    /// Returns zero if unreachable and nil if the search is incomplete or the
    /// result exceeds the requested fixed-width integer type.
    ///
    /// Both endpoints must belong to this graph. See <doc:GraphConcepts> for checking external IDs.
    @inlinable
    public func shortestPathCount<Count: Numeric>(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        as type: Count.Type = Int.self
    ) -> Count? {
        shortestPathCount(from: source, to: destination, as: type, using: .bfs())
    }
}
