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
    public struct VF2<Graph: IncidenceGraph & VertexListGraph>: IsomorphismAlgorithm where Graph.VertexDescriptor: Hashable {
        public init() { disabledTrait() }
        public func matchingVertices(_ match: @escaping (Vertex, Vertex) -> Bool) -> Self { disabledTrait() }
        public func matchingEdges(_ match: @escaping (Edge, Edge) -> Bool) -> Self { disabledTrait() }
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>?) -> Bool { disabledTrait() }
        public func findIsomorphism(
            _ graph1: Graph,
            _ graph2: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor: Graph.VertexDescriptor]? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Isomorphism\" trait of swift-graphs in Package.swift.")
    public struct WeisfeilerLehman<Graph: IncidenceGraph & VertexListGraph>: IsomorphismAlgorithm where Graph.VertexDescriptor: Hashable {
        public init(maxIterations: Int = 10) { disabledTrait() }
        public func matchingVertices(_ match: @escaping (Vertex, Vertex) -> Bool) -> Self { disabledTrait() }
        public func matchingEdges(_ match: @escaping (Edge, Edge) -> Bool) -> Self { disabledTrait() }
        public func includingIncomingEdges() -> EnhancedWeisfeilerLehman<Graph> { disabledTrait() }
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>?) -> Bool { disabledTrait() }
        public func findIsomorphism(
            _ graph1: Graph,
            _ graph2: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor: Graph.VertexDescriptor]? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Isomorphism\" trait of swift-graphs in Package.swift.")
    public struct EnhancedWeisfeilerLehman<Graph: IncidenceGraph & VertexListGraph>: IsomorphismAlgorithm where Graph.VertexDescriptor: Hashable {
        public init(maxIterations: Int = 10) { disabledTrait() }
        public func matchingVertices(_ match: @escaping (Vertex, Vertex) -> Bool) -> Self { disabledTrait() }
        public func matchingEdges(_ match: @escaping (Edge, Edge) -> Bool) -> Self { disabledTrait() }
        public func areIsomorphic(_ graph1: Graph, _ graph2: Graph, observation: AlgorithmObservation<Event>?) -> Bool { disabledTrait() }
        public func findIsomorphism(
            _ graph1: Graph,
            _ graph2: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> [Graph.VertexDescriptor: Graph.VertexDescriptor]? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Isomorphism\" trait of swift-graphs in Package.swift.")
    extension IsomorphismAlgorithm {
        @_alwaysEmitIntoClient
        public static func vf2<Graph>() -> Self where Self == VF2<Graph> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func weisfeilerLehman<Graph>(maxIterations: Int = 10) -> Self where Self == WeisfeilerLehman<Graph> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func enhancedWeisfeilerLehman<Graph>(
            maxIterations: Int = 10
        ) -> Self where Self == EnhancedWeisfeilerLehman<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Isomorphism\" trait of swift-graphs in Package.swift.")
    extension VertexListGraph where Self: IncidenceGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func isIsomorphic(to other: Self) -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func findIsomorphism(to other: Self) -> [VertexDescriptor: VertexDescriptor]? { disabledTrait() }
    }
#endif
