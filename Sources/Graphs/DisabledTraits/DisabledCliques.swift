#if GRAPHS_USES_TRAITS && !GRAPHS_CLIQUES
    // Preserve the conformance visible to existing clients of the disabled factory.
    extension DisabledAlgorithm: CliqueDetectionAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func cliques(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> CliqueDetectionResult<Graph.VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Cliques\" trait of swift-graphs in Package.swift.")
    public struct BronKerbosch<Graph: IncidenceGraph & VertexListGraph>: MaximalCliqueSequenceAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public init() { disabledTrait() }
        public func requiringReciprocalEdges() -> Self { disabledTrait() }
        public func minimumSize(_ size: Int) -> Self { disabledTrait() }
        public func containing(_ vertex: Graph.VertexDescriptor) -> Self { disabledTrait() }
        public func maximalCliques(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Cliques\" trait of swift-graphs in Package.swift.")
    extension CliqueDetectionAlgorithm {
        @_alwaysEmitIntoClient
        public static func bronKerbosch<Graph>() -> Self where Self == BronKerbosch<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Cliques\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func maximalCliques() -> AlgorithmResults<[VertexDescriptor], BronKerbosch<Self>.Event> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func cliques() -> CliqueDetectionResult<VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Cliques\" trait of swift-graphs in Package.swift.")
    extension LazyGraphQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func cliques() -> LazyAlgorithmResults<[Base.VertexDescriptor], BronKerbosch<Base>.Event> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func cliques<A: MaximalCliqueSequenceAlgorithm<Base>>(
            using strategy: A
        ) -> LazyAlgorithmResults<[Base.VertexDescriptor], A.Event> { disabledTrait() }
    }
#endif
