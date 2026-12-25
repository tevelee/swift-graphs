#if GRAPHS_USES_TRAITS && !GRAPHS_PLANARITY
    // MARK: - Strategies

    extension DisabledAlgorithm: PlanarPropertyAlgorithm where Graph: IncidenceGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
        public func isPlanar(in graph: Graph, observation: AlgorithmObservation<Never>?) -> Bool { disabledTrait() }
    }

    extension DisabledAlgorithm: PlanarEmbeddingAlgorithm, PlanarDrawingAlgorithm
    where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable {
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
        public static func leftRight<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func eulerFormula<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension PlanarEmbeddingAlgorithm {
        public static func leftRight<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension PlanarDrawingAlgorithm {
        public static func chrobakPayne<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func straightLine<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph & VertexListGraph & EdgeListGraph, Graph.VertexDescriptor: Hashable, Value == Never {
        public func embedding(using strategy: some PlanarEmbeddingAlgorithm<Graph>) -> Self { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
        public func isPlanar() -> Bool { disabledTrait() }
        public func satisfiesPlanarEdgeBound(assumingSimpleGraph: Bool = false) -> Bool { disabledTrait() }
        public func planarEmbedding() -> PlanarEmbeddingResult<VertexDescriptor> { disabledTrait() }
        public func planarDrawing() -> PlanarDrawing<VertexDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Planarity\" trait of swift-graphs in Package.swift.")
    extension PlanarEmbedding {
        public func straightLineDrawing() -> PlanarDrawing<Vertex>? { disabledTrait() }
    }
#endif
