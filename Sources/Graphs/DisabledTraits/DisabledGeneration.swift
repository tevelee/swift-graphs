#if GRAPHS_USES_TRAITS && !GRAPHS_GENERATION
    extension DisabledAlgorithm: RandomGraphAlgorithm where Graph: MutableGraph, Graph.VertexDescriptor: Hashable {
        public func appendRandomGraph(
            into graph: inout Graph,
            vertexCount: Int,
            using generator: inout some RandomNumberGenerator,
            observation: AlgorithmObservation<Never>?
        ) { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
    extension RandomGraphAlgorithm {
        @_alwaysEmitIntoClient
        public static func barabasiAlbert<Graph: MutableGraph>(
            edgesPerVertex: Int
        ) -> Self where Self == BarabasiAlbert<Graph>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func erdosRenyi<Graph>(edgeProbability: Double) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func independentEdges<G: MutableGraph>(
            _ probability: @escaping (G.VertexDescriptor, G.VertexDescriptor) -> Double
        ) -> Self where Self == DisabledAlgorithm<G, Never>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func wattsStrogatz<Graph>(
            averageDegree: Double,
            rewiringProbability: Double
        ) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
    extension RandomGraphConstructible where VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public static func randomGraph(vertexCount: Int, edgeProbability: Double = 0.5) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func randomScaleFreeGraph(vertexCount: Int, edgesPerVertex: Int = 2) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func randomSmallWorldGraph(
            vertexCount: Int,
            averageDegree: Double = 4.0,
            rewiringProbability: Double = 0.1
        ) -> Self { disabledTrait() }
    }
#endif
