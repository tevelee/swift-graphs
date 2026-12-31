#if GRAPHS_USES_TRAITS && !GRAPHS_TOURS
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

    /// The candidate choices accepted by the Tours Hamiltonian strategy.
    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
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

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value == Never {
        @_alwaysEmitIntoClient
        public func orderingCandidates(by heuristic: HeuristicHamiltonianPath<Graph>.Heuristic) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public func orderingCandidates(by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public func orderingCandidates(
            by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool
        ) -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension EulerianPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func hierholzer<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension EulerianCycleAlgorithm {
        @_alwaysEmitIntoClient
        public static func hierholzer<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension HamiltonianPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func backtracking<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func heuristic<Graph>(_ heuristic: HeuristicHamiltonianPath<Graph>.Heuristic = .degreeBased) -> Self
        where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension HamiltonianCycleAlgorithm {
        @_alwaysEmitIntoClient
        public static func backtracking<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func heuristic<Graph>(_ heuristic: HeuristicHamiltonianPath<Graph>.Heuristic = .degreeBased) -> Self
        where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension DiracPropertyAlgorithm {
        @_alwaysEmitIntoClient
        public static func standard<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension OrePropertyAlgorithm {
        @_alwaysEmitIntoClient
        public static func standard<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    // Only the graph property is unavailable so a chained call gets one trait diagnostic.
    extension HamiltonianQueries where Base: VertexListGraph {
        @_alwaysEmitIntoClient
        public func path() -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func path(from source: Base.VertexDescriptor) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func cycle() -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func path(from source: Base.VertexDescriptor, to destination: Base.VertexDescriptor) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
            disabledTrait()
        }
    }

    extension HamiltonianQueries where Base: VertexListGraph & BidirectionalGraph {
        @_alwaysEmitIntoClient
        public func satisfiesDirac() -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func satisfiesOre() -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasPath() -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasPath(using pathAlgorithm: some HamiltonianPathAlgorithm<Base>) -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasPath(
            using pathAlgorithm: some HamiltonianPathAlgorithm<Base>,
            diracAlgorithm: some DiracPropertyAlgorithm<Base>,
            oreAlgorithm: some OrePropertyAlgorithm<Base>
        ) -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasCycle() -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasCycle(using cycleAlgorithm: some HamiltonianCycleAlgorithm<Base>) -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasCycle(
            using cycleAlgorithm: some HamiltonianCycleAlgorithm<Base>,
            diracAlgorithm: some DiracPropertyAlgorithm<Base>,
            oreAlgorithm: some OrePropertyAlgorithm<Base>
        ) -> Bool { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension EulerianQueries {
        @_alwaysEmitIntoClient
        public func path() -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func cycle() -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? { disabledTrait() }
    }
#endif
