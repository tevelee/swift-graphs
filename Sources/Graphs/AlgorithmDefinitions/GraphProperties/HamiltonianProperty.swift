#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension HamiltonianQueries where Base: VertexListGraph & BidirectionalGraph {
        /// Tests the degree conditions before searching for a Hamiltonian cycle.
        /// A heuristic search can miss a cycle when neither condition holds.
        ///
        /// The standard checks and built-in searches share one listing and reuse the incidence rows.
        /// Custom strategies run on the original graph and must support repeatable reads.
        ///
        /// - Parameters:
        ///   - cycleAlgorithm: The search to run if neither test settles the question.
        ///   - diracAlgorithm: The strategy for Dirac's test of each degree.
        ///   - oreAlgorithm: The strategy for Ore's test of each pair of vertices without an edge.
        /// - Returns: Whether a condition or the supplied search establishes that a cycle exists.
        @inlinable
        public func hasCycle(
            using cycleAlgorithm: some HamiltonianCycleAlgorithm<Base>,
            diracAlgorithm: some DiracPropertyAlgorithm<Base>,
            oreAlgorithm: some OrePropertyAlgorithm<Base>
        ) -> Bool {
            graph.checkHamiltonianConditions(
                closed: true,
                dirac: diracAlgorithm,
                ore: oreAlgorithm,
                fallback: cycleAlgorithm
            ) {
                cycleAlgorithm.hamiltonianCycle(in: graph, observation: nil) != nil
            }
        }

        /// Checks if the graph has a Hamiltonian cycle. Runs the search only if neither Dirac's nor Ore's test settles the question.
        ///
        /// - Parameter cycleAlgorithm: The search to run.
        /// - Returns: `true` if the search or a test finds that the graph has a Hamiltonian cycle, `false` otherwise
        @inlinable
        public func hasCycle(using cycleAlgorithm: some HamiltonianCycleAlgorithm<Base>) -> Bool {
            hasCycle(using: cycleAlgorithm, diracAlgorithm: .standard(), oreAlgorithm: .standard())
        }

        /// Checks if the graph has a Hamiltonian cycle with Dirac's test, Ore's test and then backtracking.
        ///
        /// - Returns: `true` if the graph has a Hamiltonian cycle, `false` otherwise
        @inlinable
        public func hasCycle() -> Bool {
            graph.checkStandardHamiltonianConditions(closed: true)
        }
    }

    extension HamiltonianQueries where Base: VertexListGraph & BidirectionalGraph {
        /// Tests the degree conditions before searching for a Hamiltonian path.
        /// A heuristic search can miss a path when neither condition holds.
        ///
        /// The standard checks and built-in searches share one listing and reuse the incidence rows.
        /// Custom strategies run on the original graph and must support repeatable reads.
        ///
        /// - Parameters:
        ///   - pathAlgorithm: The search to run if neither test settles the question.
        ///   - diracAlgorithm: The strategy for Dirac's test of each degree.
        ///   - oreAlgorithm: The strategy for Ore's test of each pair of vertices without an edge.
        /// - Returns: Whether a condition or the supplied search establishes that a path exists.
        @inlinable
        public func hasPath(
            using pathAlgorithm: some HamiltonianPathAlgorithm<Base>,
            diracAlgorithm: some DiracPropertyAlgorithm<Base>,
            oreAlgorithm: some OrePropertyAlgorithm<Base>
        ) -> Bool {
            graph.checkHamiltonianConditions(
                closed: false,
                dirac: diracAlgorithm,
                ore: oreAlgorithm,
                fallback: pathAlgorithm
            ) {
                pathAlgorithm.hamiltonianPath(in: graph, observation: nil) != nil
            }
        }

        /// Checks if the graph has a Hamiltonian path. Runs the search only if neither Dirac's nor Ore's test settles the question.
        ///
        /// - Parameter pathAlgorithm: The search to run.
        /// - Returns: `true` if the search or a test finds that the graph has a Hamiltonian path, `false` otherwise
        @inlinable
        public func hasPath(using pathAlgorithm: some HamiltonianPathAlgorithm<Base>) -> Bool {
            hasPath(using: pathAlgorithm, diracAlgorithm: .standard(), oreAlgorithm: .standard())
        }

        /// Checks if the graph has a Hamiltonian path with Dirac's test, Ore's test and then backtracking.
        ///
        /// - Returns: `true` if the graph has a Hamiltonian path, `false` otherwise
        @inlinable
        public func hasPath() -> Bool {
            graph.checkStandardHamiltonianConditions(closed: false)
        }
    }
#endif

extension HamiltonianQueries where Base: BidirectionalGraph {
    /// Checks if the graph satisfies Dirac's theorem using the specified algorithm.
    ///
    /// - Parameter algorithm: The Dirac property algorithm to use
    /// - Returns: `true` if the graph satisfies Dirac's theorem, `false` otherwise
    @inlinable
    public func satisfiesDirac(
        using algorithm: some DiracPropertyAlgorithm<Base>
    ) -> Bool {
        algorithm.satisfiesDirac(in: graph, observation: nil)
    }

    /// Checks if the graph satisfies Ore's theorem using the specified algorithm.
    ///
    /// - Parameter algorithm: The Ore property algorithm to use
    /// - Returns: `true` if the graph satisfies Ore's theorem, `false` otherwise
    @inlinable
    public func satisfiesOre(
        using algorithm: some OrePropertyAlgorithm<Base>
    ) -> Bool {
        algorithm.satisfiesOre(in: graph, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension HamiltonianQueries where Base: VertexListGraph & BidirectionalGraph {
        /// Checks if the graph satisfies Dirac's theorem using standard algorithm as the default.
        /// This is the most commonly used algorithm for checking Dirac's condition.
        ///
        /// - Returns: `true` if the graph satisfies Dirac's theorem, `false` otherwise
        @inlinable
        public func satisfiesDirac() -> Bool {
            satisfiesDirac(using: .standard())
        }

        /// Checks if the graph satisfies Ore's theorem using standard algorithm as the default.
        /// This is the most commonly used algorithm for checking Ore's condition.
        ///
        /// - Returns: `true` if the graph satisfies Ore's theorem, `false` otherwise
        @inlinable
        public func satisfiesOre() -> Bool {
            satisfiesOre(using: .standard())
        }
    }
#endif

/// A protocol for Dirac property algorithms.
public protocol DiracPropertyAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & BidirectionalGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Checks if the graph satisfies Dirac's theorem for Hamiltonian cycles.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional algorithm observation.
    /// - Returns: `true` if the graph satisfies Dirac's theorem, `false` otherwise
    @inlinable
    func satisfiesDirac(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool
}

/// A protocol for Ore property algorithms.
public protocol OrePropertyAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & BidirectionalGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Checks if the graph satisfies Ore's theorem for Hamiltonian cycles.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional algorithm observation.
    /// - Returns: `true` if the graph satisfies Ore's theorem, `false` otherwise
    @inlinable
    func satisfiesOre(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool
}

extension ObservedAlgorithm: DiracPropertyAlgorithm where Base: DiracPropertyAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func satisfiesDirac(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> Bool {
        withObservation(observation) { base, combined in base.satisfiesDirac(in: graph, observation: combined) }
    }
}

extension ObservedAlgorithm: OrePropertyAlgorithm where Base: OrePropertyAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func satisfiesOre(in graph: Base.Graph, observation: AlgorithmObservation<Base.Event>?) -> Bool {
        withObservation(observation) { base, combined in base.satisfiesOre(in: graph, observation: combined) }
    }
}

extension DiracPropertyAlgorithm {
    /// Checks Dirac's condition without observing algorithm events.
    @inlinable
    public func satisfiesDirac(in graph: Graph) -> Bool {
        satisfiesDirac(in: graph, observation: nil)
    }
}

extension OrePropertyAlgorithm {
    /// Checks Ore's condition without observing algorithm events.
    @inlinable
    public func satisfiesOre(in graph: Graph) -> Bool {
        satisfiesOre(in: graph, observation: nil)
    }
}
