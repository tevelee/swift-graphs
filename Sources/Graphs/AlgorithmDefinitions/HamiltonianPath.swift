#if GRAPHS_USES_TRAITS && !GRAPHS_TOURS
    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Finds a path visiting every vertex exactly once, with both endpoints unrestricted.
    ///
    /// The Tours trait supplies `.backtracking()`. Returns `nil` if no path exists.
    @inlinable
    public func hamiltonianPath(
        using algorithm: some HamiltonianPathAlgorithm<Self>
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        algorithm.hamiltonianPath(in: self, observation: nil)
    }

    /// Finds a cycle visiting every vertex once before returning to the start.
    ///
    /// The Tours trait supplies `.backtracking()`. Returns `nil` if no cycle covers all vertices.
    @inlinable
    public func hamiltonianCycle(
        using algorithm: some HamiltonianCycleAlgorithm<Self>
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        algorithm.hamiltonianCycle(in: self, observation: nil)
    }

    /// Finds a path from `source` that visits every vertex exactly once.
    ///
    /// Returns `nil` if no such path starts at `source`.
    @inlinable
    public func hamiltonianPath(
        from source: VertexDescriptor,
        using algorithm: some HamiltonianPathAlgorithm<Self>
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        algorithm.hamiltonianPath(from: source, in: self, observation: nil)
    }

    /// Finds a path from `source` to `destination` that visits every vertex exactly once.
    ///
    /// Returns `nil` if no such path has the requested endpoints.
    @inlinable
    public func hamiltonianPath(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: some HamiltonianPathAlgorithm<Self>
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        algorithm.hamiltonianPath(from: source, to: destination, in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_TOURS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Uses backtracking to find a path visiting every vertex exactly once.
        ///
        /// Returns `nil` if no such path exists. To fix the endpoints, call
        /// `hamiltonianPath(from:to:)`. Backtracking can take exponential time.
        @inlinable
        public func hamiltonianPath() -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            hamiltonianPath(using: .backtracking())
        }

        /// Uses backtracking to visit every vertex once and return to the start.
        ///
        /// Returns `nil` if no such cycle exists. When you need only a Boolean
        /// answer, `hasHamiltonianCycle()` on a bidirectional graph can use
        /// Dirac’s and Ore’s tests to avoid a search.
        @inlinable
        public func hamiltonianCycle() -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            hamiltonianCycle(using: .backtracking())
        }

        /// Uses backtracking to visit every vertex exactly once starting at `source`.
        ///
        /// Returns `nil` if no such path starts at `source`. The last vertex is unrestricted.
        @inlinable
        public func hamiltonianPath(from source: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            hamiltonianPath(from: source, using: .backtracking())
        }

        /// Uses backtracking to visit every vertex exactly once from `source` to `destination`.
        ///
        /// Returns `nil` if no such path has the requested endpoints. To visit
        /// every vertex and return to the start, use `hamiltonianCycle()`.
        @inlinable
        public func hamiltonianPath(from source: VertexDescriptor, to destination: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            hamiltonianPath(from: source, to: destination, using: .backtracking())
        }
    }
#endif

/// A protocol for Hamiltonian path algorithms.
public protocol HamiltonianPathAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds a Hamiltonian path in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to search in
    ///   - observation: An optional algorithm observation.
    /// - Returns: A Hamiltonian path if one exists, nil otherwise
    @inlinable
    func hamiltonianPath(in graph: Graph, observation: AlgorithmObservation<Event>?) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?

    /// Finds a Hamiltonian path starting from a specific vertex.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - graph: The graph to search in
    ///   - observation: An optional algorithm observation.
    /// - Returns: A Hamiltonian path if one exists, nil otherwise
    @inlinable
    func hamiltonianPath(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?

    /// Finds a Hamiltonian path between two specific vertices.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The ending vertex
    ///   - graph: The graph to search in
    ///   - observation: An optional algorithm observation.
    /// - Returns: A Hamiltonian path if one exists, nil otherwise
    @inlinable
    func hamiltonianPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}

/// A protocol for Hamiltonian cycle algorithms.
public protocol HamiltonianCycleAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds a Hamiltonian cycle in the graph.
    ///
    /// - Parameters:
    ///   - graph: The graph to search in
    ///   - observation: An optional algorithm observation.
    /// - Returns: A Hamiltonian cycle if one exists, nil otherwise
    @inlinable
    func hamiltonianCycle(in graph: Graph, observation: AlgorithmObservation<Event>?) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}

extension ObservedAlgorithm: HamiltonianPathAlgorithm
where Base: HamiltonianPathAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func hamiltonianPath(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
        withObservation(observation) { base, combined in base.hamiltonianPath(in: graph, observation: combined) }
    }

    @inlinable
    public func hamiltonianPath(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
        withObservation(observation) { base, combined in base.hamiltonianPath(from: source, in: graph, observation: combined) }
    }

    @inlinable
    public func hamiltonianPath(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
        withObservation(observation) { base, combined in base.hamiltonianPath(from: source, to: destination, in: graph, observation: combined) }
    }
}

extension ObservedAlgorithm: HamiltonianCycleAlgorithm
where Base: HamiltonianCycleAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func hamiltonianCycle(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
        withObservation(observation) { base, combined in base.hamiltonianCycle(in: graph, observation: combined) }
    }
}

extension HamiltonianPathAlgorithm {
    /// Finds a Hamiltonian path without observing algorithm events.
    @inlinable
    public func hamiltonianPath(in graph: Graph) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        hamiltonianPath(in: graph, observation: nil)
    }

    /// Finds a Hamiltonian path from a source without observing algorithm events.
    @inlinable
    public func hamiltonianPath(
        from source: Graph.VertexDescriptor,
        in graph: Graph
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        hamiltonianPath(from: source, in: graph, observation: nil)
    }

    /// Finds a Hamiltonian path between two vertices without observing algorithm events.
    @inlinable
    public func hamiltonianPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        hamiltonianPath(from: source, to: destination, in: graph, observation: nil)
    }
}

extension HamiltonianCycleAlgorithm {
    /// Finds a Hamiltonian cycle without observing algorithm events.
    @inlinable
    public func hamiltonianCycle(in graph: Graph) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        hamiltonianCycle(in: graph, observation: nil)
    }
}
