#if GRAPHS_USES_TRAITS && !GRAPHS_GENERATION
    // Retain the published conformance. The factories below need their own event types
    // so the compiler can check an observer before diagnosing the unavailable model.
    extension DisabledAlgorithm: RandomGraphAlgorithm where Graph: MutableGraph, Graph.VertexDescriptor: Hashable {
        public func appendRandomGraph(
            into graph: inout Graph,
            vertexCount: Int,
            using generator: inout some RandomNumberGenerator,
            observation: AlgorithmObservation<Never>?
        ) { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
    public struct ErdosRenyi<Graph: MutableGraph>: RandomGraphAlgorithm where Graph.VertexDescriptor: Hashable {
        public init(edgeProbability: Double) { disabledTrait() }

        public func appendRandomGraph(
            into graph: inout Graph,
            vertexCount: Int,
            using generator: inout some RandomNumberGenerator,
            observation: AlgorithmObservation<Event>? = nil
        ) { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
    public struct WattsStrogatz<Graph: MutableGraph>: RandomGraphAlgorithm, Sendable where Graph.VertexDescriptor: Hashable {
        public init(averageDegree: Double, rewiringProbability: Double) { disabledTrait() }

        public func appendRandomGraph(
            into graph: inout Graph,
            vertexCount: Int,
            using generator: inout some RandomNumberGenerator,
            observation: AlgorithmObservation<Event>? = nil
        ) { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Generation\" trait of swift-graphs in Package.swift.")
    extension RandomGraphAlgorithm {
        @_alwaysEmitIntoClient
        public static func barabasiAlbert<Graph: MutableGraph>(
            edgesPerVertex: Int
        ) -> Self where Self == BarabasiAlbert<Graph>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func erdosRenyi<Graph: MutableGraph>(
            edgeProbability: Double
        ) -> Self where Self == ErdosRenyi<Graph>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func independentEdges<G: MutableGraph>(
            _ probability: @escaping (G.VertexDescriptor, G.VertexDescriptor) -> Double
        ) -> Self where Self == ErdosRenyi<G>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func wattsStrogatz<Graph: MutableGraph>(
            averageDegree: Double,
            rewiringProbability: Double
        ) -> Self where Self == WattsStrogatz<Graph>, Graph.VertexDescriptor: Hashable { disabledTrait() }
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
