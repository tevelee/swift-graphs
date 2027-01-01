#if GRAPHS_USES_TRAITS && !GRAPHS_TOURS
    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
#endif
extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Finds a trail that uses every edge exactly once, or returns `nil` if none exists.
    ///
    /// Vertices may repeat. The Tours trait supplies `.hierholzer()`.
    @inlinable
    public func eulerianPath(
        using algorithm: some EulerianPathAlgorithm<Self>
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        algorithm.eulerianPath(in: self, observation: nil)
    }

    /// Finds a closed trail that uses every edge exactly once, or returns `nil` if none exists.
    ///
    /// The Tours trait supplies `.hierholzer()`.
    @inlinable
    public func eulerianCycle(
        using algorithm: some EulerianCycleAlgorithm<Self>
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        algorithm.eulerianCycle(in: self, observation: nil)
    }

}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Uses Hierholzer’s algorithm to traverse every edge exactly once.
        ///
        /// The trail can revisit vertices and skip isolated vertices. It may end
        /// where it started. Use `eulerianCycle()` to require a return to the start.
        /// The result is `nil` if no such trail exists.
        @inlinable
        public func eulerianPath() -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            eulerianPath(using: .hierholzer())
        }

        /// Uses Hierholzer’s algorithm to traverse every edge once and return to the start.
        ///
        /// Returns `nil` if there is no closed trail covering all edges. For a
        /// Boolean answer without constructing a route, use `hasEulerianCycle()` in Core.
        @inlinable
        public func eulerianCycle() -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            eulerianCycle(using: .hierholzer())
        }
    }
#endif

/// A protocol for algorithms that find Eulerian paths.
public protocol EulerianPathAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: BidirectionalGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds an Eulerian path in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to find the path in.
    ///   - observation: An optional algorithm observation.
    /// - Returns: An Eulerian path, if one exists.
    func eulerianPath(in graph: Graph, observation: AlgorithmObservation<Event>?) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}

/// A protocol for algorithms that find Eulerian cycles.
public protocol EulerianCycleAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: BidirectionalGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds an Eulerian cycle in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to find the cycle in.
    ///   - observation: An optional algorithm observation.
    /// - Returns: An Eulerian cycle, if one exists.
    func eulerianCycle(in graph: Graph, observation: AlgorithmObservation<Event>?) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}

extension ObservedAlgorithm: EulerianPathAlgorithm where Base: EulerianPathAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func eulerianPath(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
        withObservation(observation) { base, combined in base.eulerianPath(in: graph, observation: combined) }
    }
}

extension ObservedAlgorithm: EulerianCycleAlgorithm where Base: EulerianCycleAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func eulerianCycle(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
        withObservation(observation) { base, combined in base.eulerianCycle(in: graph, observation: combined) }
    }
}

extension EulerianPathAlgorithm {
    /// Finds an Eulerian path without observing algorithm events.
    @inlinable
    public func eulerianPath(in graph: Graph) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        eulerianPath(in: graph, observation: nil)
    }
}

extension EulerianCycleAlgorithm {
    /// Finds an Eulerian cycle without observing algorithm events.
    @inlinable
    public func eulerianCycle(in graph: Graph) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        eulerianCycle(in: graph, observation: nil)
    }
}
