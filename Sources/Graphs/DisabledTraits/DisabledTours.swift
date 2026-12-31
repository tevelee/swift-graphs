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

    // Keep the concrete event types available to the type checker for observed strategies.
    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    public struct Hierholzer<Graph: BidirectionalGraph & VertexListGraph>: EulerianPathAlgorithm, EulerianCycleAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public init() { disabledTrait() }
        public func eulerianPath(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func eulerianCycle(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    public struct BacktrackingHamiltonianPath<Graph: IncidenceGraph & VertexListGraph>: HamiltonianPathAlgorithm, HamiltonianCycleAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public init() { disabledTrait() }
        public func orderingCandidates(by heuristic: HeuristicHamiltonianPath<Graph>.Heuristic) -> HeuristicHamiltonianPath<Graph> { disabledTrait() }
        public func orderingCandidates(
            by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool
        ) -> HeuristicHamiltonianPath<Graph> { disabledTrait() }
        public func orderingCandidates(
            by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool
        ) -> HeuristicHamiltonianPath<Graph> { disabledTrait() }

        public func hamiltonianPath(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func hamiltonianCycle(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    public struct HeuristicHamiltonianPath<Graph: IncidenceGraph & VertexListGraph>: HamiltonianPathAlgorithm, HamiltonianCycleAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public init(heuristic: Heuristic = .degreeBased) { disabledTrait() }
        public func hamiltonianPath(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func hamiltonianPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }

        public func hamiltonianCycle(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension EulerianPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func hierholzer<Graph>() -> Self where Self == Hierholzer<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension EulerianCycleAlgorithm where Self: EulerianPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func hierholzer<Graph>() -> Self where Self == Hierholzer<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension HamiltonianPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func backtracking<Graph>() -> Self where Self == BacktrackingHamiltonianPath<Graph> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func heuristic<Graph>(_ heuristic: HeuristicHamiltonianPath<Graph>.Heuristic = .degreeBased) -> Self
        where Self == HeuristicHamiltonianPath<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension HamiltonianCycleAlgorithm where Self: HamiltonianPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func backtracking<Graph>() -> Self where Self == BacktrackingHamiltonianPath<Graph> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func heuristic<Graph>(_ heuristic: HeuristicHamiltonianPath<Graph>.Heuristic = .degreeBased) -> Self
        where Self == HeuristicHamiltonianPath<Graph> { disabledTrait() }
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

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func hamiltonianPath() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hamiltonianPath(from source: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hamiltonianCycle() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hamiltonianPath(from source: VertexDescriptor, to destination: VertexDescriptor) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            disabledTrait()
        }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph & BidirectionalGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func satisfiesDirac() -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func satisfiesOre() -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasHamiltonianPath() -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasHamiltonianPath(using pathAlgorithm: some HamiltonianPathAlgorithm<Self>) -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasHamiltonianPath(
            using pathAlgorithm: some HamiltonianPathAlgorithm<Self>,
            diracAlgorithm: some DiracPropertyAlgorithm<Self>,
            oreAlgorithm: some OrePropertyAlgorithm<Self>
        ) -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasHamiltonianCycle() -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasHamiltonianCycle(using cycleAlgorithm: some HamiltonianCycleAlgorithm<Self>) -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func hasHamiltonianCycle(
            using cycleAlgorithm: some HamiltonianCycleAlgorithm<Self>,
            diracAlgorithm: some DiracPropertyAlgorithm<Self>,
            oreAlgorithm: some OrePropertyAlgorithm<Self>
        ) -> Bool { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Tours\" trait of swift-graphs in Package.swift.")
    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func eulerianPath() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func eulerianCycle() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
    }
#endif
