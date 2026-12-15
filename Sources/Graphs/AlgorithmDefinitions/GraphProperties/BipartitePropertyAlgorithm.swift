extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Checks if the graph is bipartite using the specified algorithm.
    ///
    /// - Parameter algorithm: The bipartite property algorithm to use
    /// - Returns: `true` if the graph is bipartite, `false` otherwise
    @inlinable
    public func isBipartite(
        using algorithm: some BipartitePropertyAlgorithm<Self>
    ) -> Bool {
        algorithm.isBipartite(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Checks if the graph is bipartite using DFS-based algorithm as the default.
    /// This is the most commonly used and efficient algorithm for bipartiteness checking.
    ///
    /// - Returns: `true` if the graph is bipartite, `false` otherwise
    @inlinable
    public func isBipartite() -> Bool {
        isBipartite(using: .dfs())
    }
}

/// A protocol for bipartite property algorithms.
public protocol BipartitePropertyAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Checks if the graph is bipartite.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional algorithm observation.
    /// - Returns: `true` if the graph is bipartite, `false` otherwise
    @inlinable
    func isBipartite(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool
}

extension ObservedAlgorithm: BipartitePropertyAlgorithm
where Base: BipartitePropertyAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func isBipartite(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> Bool {
        withObservation(observation) { base, combined in base.isBipartite(in: graph, observation: combined) }
    }
}

extension BipartitePropertyAlgorithm {
    /// Checks bipartiteness without observing algorithm events.
    @inlinable
    public func isBipartite(in graph: Graph) -> Bool {
        isBipartite(in: graph, observation: nil)
    }
}

/// A bipartite check that can report the side assigned to each visited vertex.
/// A conflict invalidates all assignments from that run.
public protocol BipartitionAlgorithm<Graph>: BipartitePropertyAlgorithm {
    /// Visits every weak component, stopping at the first conflict.
    func color(in graph: Graph, observation: AlgorithmObservation<Event>?, assign: (Graph.VertexDescriptor, BipartitePartition) -> Void) -> Bool
}

extension BipartitionAlgorithm {
    /// Checks the coloring without retaining arrays of partition members.
    @inlinable
    public func isBipartite(in graph: Graph, observation: AlgorithmObservation<Event>?) -> Bool {
        color(in: graph, observation: observation) { _, _ in }
    }
}

extension ObservedAlgorithm: BipartitionAlgorithm where Base: BipartitionAlgorithm {
    /// Forwards the assignments and both observers to the same coloring pass.
    public func color(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?,
        assign: (Base.Graph.VertexDescriptor, BipartitePartition) -> Void
    ) -> Bool {
        withObservation(observation) { base, combined in base.color(in: graph, observation: combined, assign: assign) }
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Returns both sides in discovery order, or nil if any edge joins vertices on the same side.
    @inlinable
    public func bipartition(using algorithm: some BipartitionAlgorithm<Self>) -> (left: [VertexDescriptor], right: [VertexDescriptor])? {
        var left: [VertexDescriptor] = []
        var right: [VertexDescriptor] = []
        let valid = algorithm.color(in: self, observation: nil) { vertex, side in
            switch side {
                case .left: left.append(vertex)
                case .right: right.append(vertex)
            }
        }
        return valid ? (left, right) : nil
    }
}
