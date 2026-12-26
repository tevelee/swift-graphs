#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IncidenceGraph where Self: VertexListGraph & BidirectionalGraph, VertexDescriptor: Hashable {
        /// Checks if the graph has a Hamiltonian cycle using a hybrid approach:
        /// 1. First tries quick theorem checks (Dirac/Ore)
        /// 2. Falls back to more expensive algorithms if theorems don't apply
        ///
        /// The standard checks and built-in searches share one listing and reuse the incidence rows.
        /// Custom strategies run on the original graph and must support repeatable reads.
        ///
        /// - Parameters:
        ///   - cycleAlgorithm: The search to run if neither test settles the question.
        ///   - diracAlgorithm: The strategy for Dirac's test of each degree.
        ///   - oreAlgorithm: The strategy for Ore's test of each pair of vertices without an edge.
        /// - Returns: `true` if the graph has a Hamiltonian cycle, `false` otherwise
        @inlinable
        public func hasHamiltonianCycle(
            using cycleAlgorithm: some HamiltonianCycleAlgorithm<Self>,
            diracAlgorithm: some DiracPropertyAlgorithm<Self>,
            oreAlgorithm: some OrePropertyAlgorithm<Self>
        ) -> Bool {
            checkHamiltonianConditions(
                closed: true,
                dirac: diracAlgorithm,
                ore: oreAlgorithm,
                fallback: cycleAlgorithm
            ) {
                cycleAlgorithm.hamiltonianCycle(in: self, observation: nil) != nil
            }
        }

        /// Checks if the graph has a Hamiltonian cycle. Runs the search only if neither Dirac's nor Ore's test settles the question.
        ///
        /// - Parameter cycleAlgorithm: The search to run.
        /// - Returns: `true` if the search or a test finds that the graph has a Hamiltonian cycle, `false` otherwise
        @inlinable
        public func hasHamiltonianCycle(using cycleAlgorithm: some HamiltonianCycleAlgorithm<Self>) -> Bool {
            hasHamiltonianCycle(using: cycleAlgorithm, diracAlgorithm: .standard(), oreAlgorithm: .standard())
        }

        /// Checks if the graph has a Hamiltonian cycle with Dirac's test, Ore's test and then backtracking.
        ///
        /// - Returns: `true` if the graph has a Hamiltonian cycle, `false` otherwise
        @inlinable
        public func hasHamiltonianCycle() -> Bool {
            checkStandardHamiltonianConditions(closed: true)
        }
    }

    extension IncidenceGraph where Self: VertexListGraph & BidirectionalGraph, VertexDescriptor: Hashable {
        /// Checks if the graph has a Hamiltonian path using a hybrid approach:
        /// 1. First tries quick theorem checks (Dirac/Ore) - if satisfied, cycle exists, so path exists
        /// 2. Falls back to more expensive algorithms if theorems don't apply
        ///
        /// The standard checks and built-in searches share one listing and reuse the incidence rows.
        /// Custom strategies run on the original graph and must support repeatable reads.
        ///
        /// - Parameters:
        ///   - pathAlgorithm: The search to run if neither test settles the question.
        ///   - diracAlgorithm: The strategy for Dirac's test of each degree.
        ///   - oreAlgorithm: The strategy for Ore's test of each pair of vertices without an edge.
        /// - Returns: `true` if the graph has a Hamiltonian path, `false` otherwise
        @inlinable
        public func hasHamiltonianPath(
            using pathAlgorithm: some HamiltonianPathAlgorithm<Self>,
            diracAlgorithm: some DiracPropertyAlgorithm<Self>,
            oreAlgorithm: some OrePropertyAlgorithm<Self>
        ) -> Bool {
            checkHamiltonianConditions(
                closed: false,
                dirac: diracAlgorithm,
                ore: oreAlgorithm,
                fallback: pathAlgorithm
            ) {
                pathAlgorithm.hamiltonianPath(in: self, observation: nil) != nil
            }
        }

        /// Checks if the graph has a Hamiltonian path. Runs the search only if neither Dirac's nor Ore's test settles the question.
        ///
        /// - Parameter pathAlgorithm: The search to run.
        /// - Returns: `true` if the search or a test finds that the graph has a Hamiltonian path, `false` otherwise
        @inlinable
        public func hasHamiltonianPath(using pathAlgorithm: some HamiltonianPathAlgorithm<Self>) -> Bool {
            hasHamiltonianPath(using: pathAlgorithm, diracAlgorithm: .standard(), oreAlgorithm: .standard())
        }

        /// Checks if the graph has a Hamiltonian path with Dirac's test, Ore's test and then backtracking.
        ///
        /// - Returns: `true` if the graph has a Hamiltonian path, `false` otherwise
        @inlinable
        public func hasHamiltonianPath() -> Bool {
            checkStandardHamiltonianConditions(closed: false)
        }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_ADVANCED
    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: BidirectionalGraph, VertexDescriptor: Hashable {
    /// Checks if the graph satisfies Dirac's theorem using the specified algorithm.
    ///
    /// - Parameter algorithm: The Dirac property algorithm to use
    /// - Returns: `true` if the graph satisfies Dirac's theorem, `false` otherwise
    @inlinable
    public func satisfiesDirac(
        using algorithm: some DiracPropertyAlgorithm<Self>
    ) -> Bool {
        algorithm.satisfiesDirac(in: self, observation: nil)
    }

    /// Checks if the graph satisfies Ore's theorem using the specified algorithm.
    ///
    /// - Parameter algorithm: The Ore property algorithm to use
    /// - Returns: `true` if the graph satisfies Ore's theorem, `false` otherwise
    @inlinable
    public func satisfiesOre(
        using algorithm: some OrePropertyAlgorithm<Self>
    ) -> Bool {
        algorithm.satisfiesOre(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IncidenceGraph where Self: VertexListGraph & BidirectionalGraph, VertexDescriptor: Hashable {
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
