#if GRAPHS_USES_TRAITS && !GRAPHS_ANALYSIS
    // MARK: - Centrality

    extension DisabledAlgorithm: CentralityAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func centrality(in graph: Graph, observation: AlgorithmObservation<Never>?) -> CentralityResult<Graph.VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension CentralityAlgorithm {
        @_alwaysEmitIntoClient
        public static func betweenness<Graph>(normalized: Bool = true) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func betweenness<Graph>(
            normalized: Bool = true,
            isDirected: Bool
        ) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func betweenness<Search: SingleSourceAllShortestPathsAlgorithm>(
            using search: Search,
            normalized: Bool = true,
            isDirected: Bool = true
        ) -> Self where Self == DisabledAlgorithm<Search.Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func closeness<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func harmonic<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func harmonic<A: ShortestDistancesAlgorithm>(using strategy: A) -> Self where Self == DisabledAlgorithm<A.Graph, Never> {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public static func closeness<A: ShortestDistancesAlgorithm>(using strategy: A) -> Self where Self == DisabledAlgorithm<A.Graph, Never> {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public static func degree<Graph>(normalized: Bool = true) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func eigenvector<Graph>(
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func pageRank<Graph>(
            dampingFactor: Double = 0.85,
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value == Never {
        @_alwaysEmitIntoClient
        public func unnormalized() -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public func weighted(by strength: CostDefinition<Graph, Double>) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public func converging(to tolerance: Double) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public func personalized<Weights: PropertyMap<Graph.VertexDescriptor, Double>>(by weights: Weights) -> PersonalizedPageRank<Graph, Weights> {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public func withResolution(_ resolution: Double) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public func ordered(using strategy: some VertexOrderingAlgorithm<Graph>) -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm: PageRankAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value == Never {
        @_alwaysEmitIntoClient
        public func centrality(
            in graph: Graph,
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Never>?
        ) -> PageRankConvergence { disabledTrait() }
    }

    // Personalized queries throw. Keep them distinct from ordinary PageRank during implicit member lookup.
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    public struct PersonalizedPageRank<Graph: IncidenceGraph & VertexListGraph, Weights: PropertyMap<Graph.VertexDescriptor, Double>>:
        PersonalizedPageRankAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public typealias Event = Never

        private init() {}

        public func weighted(by strength: CostDefinition<Graph, Double>) -> Self { disabledTrait() }
        public func converging(to tolerance: Double) -> Self { disabledTrait() }

        public func centrality(
            in graph: Graph,
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Never>?
        ) throws -> PageRankConvergence { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension PersonalizedPageRankAlgorithm {
        @_alwaysEmitIntoClient
        public static func pageRank<G>(
            dampingFactor: Double = 0.85,
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> DisabledAlgorithm<G, Never> where Self == PersonalizedPageRank<G, DictionaryPropertyMap<G.VertexDescriptor, Double>> { disabledTrait() }

        @_alwaysEmitIntoClient
        public static func pageRank<G, Weights>(
            personalization weights: Weights,
            dampingFactor: Double = 0.85,
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> Self where Self == PersonalizedPageRank<G, Weights> { disabledTrait() }
    }

    // MARK: - Coloring

    extension DisabledAlgorithm: ColoringAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value: Hashable {
        public func coloring(in graph: Graph, observation: AlgorithmObservation<Never>?) -> GraphColoring<Graph.VertexDescriptor, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension ColoringAlgorithm where Color == Int {
        @_alwaysEmitIntoClient
        public static func dsatur<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func greedy<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func sequential<Graph>(
            orderUsing orderingAlgorithm: some VertexOrderingAlgorithm<Graph>
        ) -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func welshPowell<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value: IntegerBasedColor {
        @_alwaysEmitIntoClient
        public func ordered(by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public func ordered(using order: some VertexOrderingAlgorithm<Graph>) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public func breakingTies(by precedes: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self { disabledTrait() }
    }

    // MARK: - Communities and orderings

    extension DisabledAlgorithm: CommunityDetectionAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func communities(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> CommunityDetectionResult<Graph.VertexDescriptor> { disabledTrait() }
    }

    extension DisabledAlgorithm: VertexOrderingAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func vertexOrder(in graph: Graph, observation: AlgorithmObservation<Never>?) -> [Graph.VertexDescriptor] { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension CommunityDetectionAlgorithm {
        @_alwaysEmitIntoClient
        public static func louvain<Graph>(resolution: Double = 1.0) -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension VertexOrderingAlgorithm {
        @_alwaysEmitIntoClient
        public static func largestDegreeFirst<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func sorted<G: IncidenceGraph & VertexListGraph>(
            by precedes: @escaping (G.VertexDescriptor, G.VertexDescriptor) -> Bool
        ) -> Self where Self == DisabledAlgorithm<G, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func reverseCuthillMcKee<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func smallestLastVertex<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    /// Queries about the greatest distance from each vertex to any destination.
    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    public struct DistanceMetricQueries<Base: IncidenceGraph & VertexListGraph> where Base.VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func eccentricities<A: ShortestDistancesAlgorithm>(using strategy: A) -> Eccentricities<Base.VertexDescriptor, A.Distance>
        where A.Graph == Base, A.Distance: Comparable { disabledTrait() }
        @_alwaysEmitIntoClient
        public func eccentricity<D: Comparable>(of source: Base.VertexDescriptor, using strategy: some ShortestDistancesAlgorithm<Base, D>) -> Cost<D>? {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public func radius<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Base, D>) -> Cost<D>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func diameter<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Base, D>) -> Cost<D>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func eccentricities<W: NonnegativeWeight>(weight: CostDefinition<Base, W>) -> Eccentricities<Base.VertexDescriptor, W.Distance> {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public func eccentricity<W: NonnegativeWeight>(of source: Base.VertexDescriptor, weight: CostDefinition<Base, W>) -> Cost<W.Distance>? {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public func radius<W: NonnegativeWeight>(weight: CostDefinition<Base, W>) -> Cost<W.Distance>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func diameter<W: NonnegativeWeight>(weight: CostDefinition<Base, W>) -> Cost<W.Distance>? { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public var distanceMetrics: DistanceMetricQueries<Self> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func centrality() -> CentralityResult<VertexDescriptor> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func coloring() -> GraphColoring<VertexDescriptor, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func coloring<Color: IntegerBasedColor>(
            storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>
        ) -> ColoringSummary { disabledTrait() }
        @_alwaysEmitIntoClient
        public func communities() -> CommunityDetectionResult<VertexDescriptor> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func vertexOrder() -> VertexOrdering<VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Analysis\" trait of swift-graphs in Package.swift.")
    extension BidirectionalGraph where Self: VertexListGraph {
        @_alwaysEmitIntoClient
        public func coloring<Color: IntegerBasedColor>(
            storingIn colors: inout some MutablePropertyMap<VertexDescriptor, Color?>
        ) -> ColoringSummary { disabledTrait() }
    }
#endif
