extension IncidenceGraph where Self: EdgeListGraph, VertexDescriptor: Hashable {
    /// Tests whether the graph is planar. The Planarity trait provides
    /// `.leftRight()` for graphs that list both vertices and edges.
    ///
    /// - Parameter algorithm: The planar property algorithm to use
    /// - Returns: `true` if the graph is planar, `false` otherwise
    @inlinable
    public func isPlanar(
        using algorithm: some PlanarPropertyAlgorithm<Self>
    ) -> Bool {
        algorithm.isPlanar(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    extension IncidenceGraph where Self: EdgeListGraph, VertexDescriptor: Hashable {
        /// Decides planarity with the Left–Right test on the simple undirected graph.
        /// Without a vertex list, the test uses edge endpoints. Isolates cannot change the answer.
        /// On graphs that also list vertices, use `planarEmbedding()` for a witness.
        ///
        /// - Returns: `true` if the graph is planar, `false` otherwise
        @inlinable
        public func isPlanar() -> Bool {
            isPlanar(using: .leftRight())
        }
    }
#endif

/// A protocol for planar property algorithms.
public protocol PlanarPropertyAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & EdgeListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Checks if the graph is planar.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional algorithm observation.
    /// - Returns: `true` if the graph is planar, `false` otherwise
    @inlinable
    func isPlanar(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool
}

extension ObservedAlgorithm: PlanarPropertyAlgorithm where Base: PlanarPropertyAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func isPlanar(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> Bool {
        withObservation(observation) { base, combined in base.isPlanar(in: graph, observation: combined) }
    }
}

extension PlanarPropertyAlgorithm {
    /// Checks planarity without observing algorithm events.
    @inlinable
    public func isPlanar(in graph: Graph) -> Bool {
        isPlanar(in: graph, observation: nil)
    }
}
