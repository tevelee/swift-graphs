#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    // MARK: - Centrality

    extension DisabledAlgorithm: CentralityAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func centrality(in graph: Graph, observation: AlgorithmObservation<Never>?) -> CentralityResult<Graph.VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension CentralityAlgorithm {
        public static func betweenness<Graph>(normalized: Bool = true) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func closeness<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func harmonic<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func harmonic<A: ShortestDistancesAlgorithm>(using strategy: A) -> Self where Self == DisabledAlgorithm<A.Graph, Never> {
            disabledTrait()
        }
        public static func closeness<A: ShortestDistancesAlgorithm>(using strategy: A) -> Self where Self == DisabledAlgorithm<A.Graph, Never> {
            disabledTrait()
        }
        public static func degree<Graph>(normalized: Bool = true) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func eigenvector<Graph>(
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func pageRank<Graph>(
            dampingFactor: Double = 0.85,
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    // MARK: - Coloring

    extension DisabledAlgorithm: ColoringAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value: Hashable {
        public func color(graph: Graph, observation: AlgorithmObservation<Never>?) -> GraphColoring<Graph.VertexDescriptor, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension ColoringAlgorithm where Color == Int {
        public static func dsatur<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
        public static func greedy<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
        public static func sequential<Graph>(
            orderUsing orderingAlgorithm: some VertexOrderingAlgorithm<Graph>
        ) -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
        public static func welshPowell<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
    }

    // MARK: - Communities and orderings

    extension DisabledAlgorithm: CommunityDetectionAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func detectCommunities(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> CommunityDetectionResult<Graph.VertexDescriptor> { disabledTrait() }
    }

    extension DisabledAlgorithm: VertexOrderingAlgorithm
    where Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph, Graph.VertexDescriptor: Hashable {
        public func orderVertices(in graph: Graph, observation: AlgorithmObservation<Never>?) -> [Graph.VertexDescriptor] { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension CommunityDetectionAlgorithm {
        public static func louvain<Graph>(resolution: Double = 1.0) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension VertexOrderingAlgorithm {
        public static func reverseCuthillMcKee<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func smallestLastVertex<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        public func eccentricities<A: ShortestDistancesAlgorithm>(using strategy: A) -> Eccentricities<VertexDescriptor, A.Distance>
        where A.Graph == Self, A.Distance: Comparable { disabledTrait() }
        public func eccentricity<D: Comparable>(of source: VertexDescriptor, using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            disabledTrait()
        }
        public func radius<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? { disabledTrait() }
        public func diameter<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? { disabledTrait() }
        public func centrality() -> CentralityResult<VertexDescriptor> { disabledTrait() }
        public func colorGraph() -> GraphColoring<VertexDescriptor, Int> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph & EdgeListGraph, VertexDescriptor: Hashable {
        public func detectCommunities() -> CommunityDetectionResult<VertexDescriptor> { disabledTrait() }
        public func planarDrawing() -> PlanarDrawing<VertexDescriptor>? { disabledTrait() }
        public func planarEmbedding() -> PlanarEmbeddingResult<VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph & BidirectionalGraph, VertexDescriptor: Hashable {
        public func orderVertices() -> VertexOrdering<VertexDescriptor> { disabledTrait() }
        public func orderVerticesForBandwidthReduction() -> VertexOrdering<VertexDescriptor> { disabledTrait() }
    }
#endif
