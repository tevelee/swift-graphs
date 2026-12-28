extension HamiltonianQueries where Base: VertexListGraph {
    /// Finds a Hamiltonian path using the specified algorithm.
    ///
    /// - Parameter algorithm: The Hamiltonian path algorithm to use
    /// - Returns: The path found by the strategy, or `nil` if it found none.
    @inlinable
    public func path(
        using algorithm: some HamiltonianPathAlgorithm<Base>
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        algorithm.hamiltonianPath(in: graph, observation: nil)
    }

    /// Finds a Hamiltonian cycle using the specified algorithm.
    ///
    /// - Parameter algorithm: The Hamiltonian cycle algorithm to use
    /// - Returns: The cycle found by the strategy, or `nil` if it found none.
    @inlinable
    public func cycle(
        using algorithm: some HamiltonianCycleAlgorithm<Base>
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        algorithm.hamiltonianCycle(in: graph, observation: nil)
    }

    /// Finds a Hamiltonian path from a specific source using the specified algorithm.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - algorithm: The Hamiltonian path algorithm to use
    /// - Returns: The path found by the strategy, or `nil` if it found none.
    @inlinable
    public func path(
        from source: Base.VertexDescriptor,
        using algorithm: some HamiltonianPathAlgorithm<Base>
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        algorithm.hamiltonianPath(from: source, in: graph, observation: nil)
    }

    /// Finds a Hamiltonian path between two specific vertices using the specified algorithm.
    ///
    /// - Parameters:
    ///   - source: The starting vertex
    ///   - destination: The ending vertex
    ///   - algorithm: The Hamiltonian path algorithm to use
    /// - Returns: The path found by the strategy, or `nil` if it found none.
    @inlinable
    public func path(
        from source: Base.VertexDescriptor,
        to destination: Base.VertexDescriptor,
        using algorithm: some HamiltonianPathAlgorithm<Base>
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        algorithm.hamiltonianPath(from: source, to: destination, in: graph, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension HamiltonianQueries where Base: VertexListGraph {
        /// Finds a path through every vertex using exhaustive backtracking.
        ///
        /// - Returns: The path found by the strategy, or `nil` if it found none.
        @inlinable
        public func path() -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            path(using: .backtracking())
        }

        /// Finds a cycle through every vertex using exhaustive backtracking.
        ///
        /// - Returns: The cycle found by the strategy, or `nil` if it found none.
        @inlinable
        public func cycle() -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            cycle(using: .backtracking())
        }

        /// Finds a path through every vertex from the given start using backtracking.
        ///
        /// - Parameter source: The starting vertex
        /// - Returns: The path found by the strategy, or `nil` if it found none.
        @inlinable
        public func path(from source: Base.VertexDescriptor) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            path(from: source, using: .backtracking())
        }

        /// Finds a path through every vertex from the given start to the given end using backtracking.
        @inlinable
        public func path(from source: Base.VertexDescriptor, to destination: Base.VertexDescriptor) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            path(from: source, to: destination, using: .backtracking())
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
