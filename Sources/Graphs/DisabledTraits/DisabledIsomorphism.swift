#if GRAPHS_USES_TRAITS && !GRAPHS_ISOMORPHISM
    extension DisabledAlgorithm: IsomorphismAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Never>?) -> Bool { disabledTrait() }
        public func findIsomorphism(
            _ graph1: Graph,
            _ graph2: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> [Graph.VertexDescriptor: Graph.VertexDescriptor]? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Isomorphism\" trait of swift-graphs in Package.swift.")
    extension IsomorphismAlgorithm {
        @_alwaysEmitIntoClient
        public static func vf2<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func weisfeilerLehman<Graph>(maxIterations: Int = 10) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func enhancedWeisfeilerLehman<Graph>(
            maxIterations: Int = 10
        ) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Isomorphism\" trait of swift-graphs in Package.swift.")
    extension VertexListGraph where Self: IncidenceGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func isIsomorphic(to other: Self) -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func findIsomorphism(to other: Self) -> [VertexDescriptor: VertexDescriptor]? { disabledTrait() }
    }
#endif
