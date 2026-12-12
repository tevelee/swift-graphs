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
        public static func barabasiAlbert<Graph>(averageDegree: Double) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func erdosRenyi<Graph>(edgeProbability: Double) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func wattsStrogatz<Graph>(
            averageDegree: Double,
            rewiringProbability: Double
        ) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
    extension RandomGraphConstructible where VertexDescriptor: Hashable {
        public static func randomGraph(vertexCount: Int, edgeProbability: Double = 0.5) -> Self { disabledTrait() }
        public static func randomScaleFreeGraph(vertexCount: Int, averageDegree: Double = 2.0) -> Self where Self: BidirectionalGraph { disabledTrait() }
        public static func randomSmallWorldGraph(
            vertexCount: Int,
            averageDegree: Double = 4.0,
            rewiringProbability: Double = 0.1
        ) -> Self { disabledTrait() }
    }
#endif
