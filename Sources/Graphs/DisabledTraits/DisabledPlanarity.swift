#if GRAPHS_USES_TRAITS && !GRAPHS_PLANARITY
    // MARK: - Strategies

    extension DisabledAlgorithm: PlanarPropertyAlgorithm where Graph: IncidenceGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
        public func isPlanar(in graph: Graph, observation: AlgorithmObservation<Never>?) -> Bool { disabledTrait() }
    }

    extension DisabledAlgorithm: PlanarEmbeddingAlgorithm, PlanarDrawingAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func planarEmbedding(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> PlanarEmbeddingResult<Graph.VertexDescriptor> { disabledTrait() }

        public func planarDrawing(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> PlanarDrawing<Graph.VertexDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension PlanarPropertyAlgorithm {
        @_alwaysEmitIntoClient
        public static func leftRight<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func eulerFormula<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension PlanarEmbeddingAlgorithm {
        @_alwaysEmitIntoClient
        public static func leftRight<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension PlanarDrawingAlgorithm {
        @_alwaysEmitIntoClient
        public static func chrobakPayne<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func straightLine<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value == Never {
        @_alwaysEmitIntoClient
        public func embedding(using strategy: some PlanarEmbeddingAlgorithm<Graph>) -> Self { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension EdgeListGraph where Self: IncidenceGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func isPlanar() -> Bool { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func satisfiesPlanarEdgeBound(assumingSimpleGraph: Bool) -> Bool { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension VertexListGraph where Self: IncidenceGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func satisfiesPlanarEdgeBound() -> Bool { disabledTrait() }
        @_alwaysEmitIntoClient
        public func planarEmbedding() -> PlanarEmbeddingResult<VertexDescriptor> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func planarDrawing() -> PlanarDrawing<VertexDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension PlanarEmbedding {
        @_alwaysEmitIntoClient
        public func straightLineDrawing() -> PlanarDrawing<Vertex>? { disabledTrait() }
    }
#endif
