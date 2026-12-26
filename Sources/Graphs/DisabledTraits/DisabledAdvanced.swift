#if GRAPHS_USES_TRAITS && !GRAPHS_ADVANCED
    // MARK: - Cliques

    extension DisabledAlgorithm: CliqueDetectionAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func findCliques(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> CliqueDetectionResult<Graph.VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension CliqueDetectionAlgorithm {
        public static func bronKerbosch<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    // MARK: - Eulerian and Hamiltonian paths

    extension DisabledAlgorithm: EulerianPathAlgorithm, EulerianCycleAlgorithm
    where Graph: BidirectionalGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func eulerianPath(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func eulerianCycle(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }
    }

    extension DisabledAlgorithm: HamiltonianPathAlgorithm, HamiltonianCycleAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func hamiltonianPath(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func hamiltonianCycle(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }
    }

    extension DisabledAlgorithm: DiracPropertyAlgorithm, OrePropertyAlgorithm
    where Graph: IncidenceGraph & BidirectionalGraph, Graph.VertexDescriptor: Hashable {
        public func satisfiesDirac(in graph: Graph, observation: AlgorithmObservation<Never>?) -> Bool { disabledTrait() }
        public func satisfiesOre(in graph: Graph, observation: AlgorithmObservation<Never>?) -> Bool { disabledTrait() }
    }

    /// The candidate choices accepted by the Advanced Hamiltonian strategy.
    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    public enum HeuristicHamiltonianPath<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
        /// How to order unvisited successors.
        public enum Heuristic {
            /// Visit lower-degree vertices first.
            case degreeBased
            /// Try candidates in random order.
            case random
            /// Use the nearest-neighbor heuristic.
            case nearestNeighbor
        }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value == Never {
        public func orderingCandidates(by heuristic: HeuristicHamiltonianPath<Graph>.Heuristic) -> Self { disabledTrait() }
        public func orderingCandidates(by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self { disabledTrait() }
        public func orderingCandidates(
            by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool
        ) -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension EulerianPathAlgorithm {
        public static func hierholzer<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension EulerianCycleAlgorithm {
        public static func hierholzer<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension HamiltonianPathAlgorithm {
        public static func backtracking<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func heuristic<Graph>(_ heuristic: HeuristicHamiltonianPath<Graph>.Heuristic = .degreeBased) -> Self
        where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension HamiltonianCycleAlgorithm {
        public static func backtracking<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func heuristic<Graph>(_ heuristic: HeuristicHamiltonianPath<Graph>.Heuristic = .degreeBased) -> Self
        where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension DiracPropertyAlgorithm {
        public static func standard<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension OrePropertyAlgorithm {
        public static func standard<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    // MARK: - Isomorphism

    extension DisabledAlgorithm: IsomorphismAlgorithm
    where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Never>?) -> Bool { disabledTrait() }
        public func findIsomorphism(
            _ graph1: Graph,
            _ graph2: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> [Graph.VertexDescriptor: Graph.VertexDescriptor]? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension IsomorphismAlgorithm {
        public static func vf2<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func weisfeilerLehman<Graph>(maxIterations: Int = 10) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func enhancedWeisfeilerLehman<Graph>(
            maxIterations: Int = 10
        ) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        public func maximalCliques() -> AlgorithmResults<[VertexDescriptor], Never> { disabledTrait() }
        public func findCliques() -> CliqueDetectionResult<VertexDescriptor> { disabledTrait() }
        public func hamiltonianPath() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
        public func hamiltonianPath(from source: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
        public func hamiltonianCycle() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph & BidirectionalGraph, VertexDescriptor: Hashable {
        public func satisfiesDirac() -> Bool { disabledTrait() }
        public func satisfiesOre() -> Bool { disabledTrait() }
        public func hasHamiltonianPath() -> Bool { disabledTrait() }
        public func hasHamiltonianPath(using pathAlgorithm: some HamiltonianPathAlgorithm<Self>) -> Bool { disabledTrait() }
        public func hasHamiltonianPath(
            using pathAlgorithm: some HamiltonianPathAlgorithm<Self>,
            diracAlgorithm: some DiracPropertyAlgorithm<Self>,
            oreAlgorithm: some OrePropertyAlgorithm<Self>
        ) -> Bool { disabledTrait() }
        public func hasHamiltonianCycle() -> Bool { disabledTrait() }
        public func hasHamiltonianCycle(using cycleAlgorithm: some HamiltonianCycleAlgorithm<Self>) -> Bool { disabledTrait() }
        public func hasHamiltonianCycle(
            using cycleAlgorithm: some HamiltonianCycleAlgorithm<Self>,
            diracAlgorithm: some DiracPropertyAlgorithm<Self>,
            oreAlgorithm: some OrePropertyAlgorithm<Self>
        ) -> Bool { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
        public func isIsomorphic(to other: Self) -> Bool { disabledTrait() }
        public func findIsomorphism(to other: Self) -> [VertexDescriptor: VertexDescriptor]? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        public func eulerianPath() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
        public func eulerianCycle() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
    }
#endif
