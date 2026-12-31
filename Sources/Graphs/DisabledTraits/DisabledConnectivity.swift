#if GRAPHS_USES_TRAITS && !GRAPHS_CONNECTIVITY
    // MARK: - Strategies

    extension DisabledAlgorithm: DominatorsAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func dominatorForest(
            from entries: some Sequence<Graph.VertexDescriptor>,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> DominatorForest<Graph.VertexDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension DominatorsAlgorithm {
        @_alwaysEmitIntoClient
        public static func iterative<G>() -> Self where Self == DisabledAlgorithm<G, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func dominatorForest(from entries: some Sequence<VertexDescriptor>) -> DominatorForest<VertexDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func dominatorTree(from entry: VertexDescriptor) -> DominatorTree<VertexDescriptor>? { disabledTrait() }
    }

    extension DisabledAlgorithm: ConnectedComponentsAlgorithm, StronglyConnectedComponentsAlgorithm, TopologicalSortAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func connectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> ConnectedComponentsResult<Graph.VertexDescriptor> { disabledTrait() }

        public func stronglyConnectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> { disabledTrait() }

        public func topologicalSort(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> TopologicalSortResult<Graph.VertexDescriptor> { disabledTrait() }
    }

    extension DisabledAlgorithm: ArticulationPointsAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
        public func articulationPoints(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> ArticulationPointsResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }
    }

    // Keep the vertex type available to component observers so the diagnostic names the missing trait.
    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    public struct DisabledComponentAlgorithm<Graph: IncidenceGraph>: ConnectedComponentsAlgorithm, StronglyConnectedComponentsAlgorithm,
        WeakComponentSequenceAlgorithm, StrongComponentSequenceAlgorithm
    where Graph.VertexDescriptor: Hashable {
        private init() {}

        // These events only support type checking. Indirection reduces the code needed
        // to copy their generic payloads when the algorithm is unavailable.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public indirect enum Event: ComponentFinishedEvent, VertexDiscoveredEvent, EdgeExaminedEvent {
            case vertexDiscovered(Graph.VertexDescriptor)
            case edgeExamined(Graph.EdgeDescriptor)
            case componentFinished([Graph.VertexDescriptor])

            public static func discoveredVertex(from event: Self) -> Graph.VertexDescriptor? { disabledTrait() }
            public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? { disabledTrait() }
            public static func finishedComponent(from event: Self) -> [Graph.VertexDescriptor]? { disabledTrait() }
        }

        public func weakComponents(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event> { disabledTrait() }
        public func strongComponents(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event> { disabledTrait() }

        public func connectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ConnectedComponentsResult<Graph.VertexDescriptor> { disabledTrait() }

        public func stronglyConnectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension ConnectedComponentsAlgorithm {
        @_alwaysEmitIntoClient
        public static func dfs<Graph>() -> Self where Self == DisabledComponentAlgorithm<Graph> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func unionFind<Graph>() -> Self where Self == DisabledComponentAlgorithm<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension StronglyConnectedComponentsAlgorithm {
        @_alwaysEmitIntoClient
        public static func kosaraju<Graph>() -> Self where Self == DisabledComponentAlgorithm<Graph> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func tarjan<Graph>() -> Self where Self == DisabledComponentAlgorithm<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension TopologicalSortAlgorithm {
        @_alwaysEmitIntoClient
        public static func dfs<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func kahn<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension ArticulationPointsAlgorithm {
        @_alwaysEmitIntoClient
        public static func tarjan<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension BidirectionalGraph where Self: VertexListGraph {
        @_alwaysEmitIntoClient
        public func labelWeaklyConnectedComponents(
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>
        ) -> Int { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func labelWeaklyConnectedComponents(
            storingIn labels: inout some MutablePropertyMap<VertexDescriptor, Int?>
        ) -> Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public func weakComponentSequence() -> AlgorithmResults<[VertexDescriptor], DisabledComponentAlgorithm<Self>.Event> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func strongComponentSequence() -> AlgorithmResults<[VertexDescriptor], DisabledComponentAlgorithm<Self>.Event> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func connectedComponents() -> ConnectedComponentsResult<VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func readyGenerations() -> AlgorithmResults<[VertexDescriptor], Never> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func acyclicView() -> DAGView<Self>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func topologicalSort() -> TopologicalSortResult<VertexDescriptor> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func topologicalGenerations(using algorithm: some TopologicalSortAlgorithm<Self>) -> [[VertexDescriptor]]? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func topologicalGenerations() -> [[VertexDescriptor]]? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func findCycle() -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func edgesBreakingCycles() -> [EdgeDescriptor] { disabledTrait() }
        @_alwaysEmitIntoClient
        public func edgesBreakingCycles<Weight: NonnegativeWeight>(weight: CostDefinition<Self, Weight>) -> [EdgeDescriptor] { disabledTrait() }
        @_alwaysEmitIntoClient
        public func condensation(
            using algorithm: some StronglyConnectedComponentsAlgorithm<Self>
        ) -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func condensation() -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func longestPath<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func articulationPoints() -> ArticulationPointsResult<VertexDescriptor, EdgeDescriptor> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func transitiveReduction(using algorithm: some TopologicalSortAlgorithm<Self>) -> FilteredGraphView<Self>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func transitiveReduction() -> FilteredGraphView<Self>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func longestPath<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func pathCount<Count: Numeric>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            as type: Count.Type = Int.self
        ) -> Count? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func stronglyConnectedComponents() -> StronglyConnectedComponentsResult<VertexDescriptor> { disabledTrait() }
    }
#endif

#if GRAPHS_USES_TRAITS && !GRAPHS_CONNECTIVITY
    // DisabledAlgorithm.Event is Never. Use the same event selectors as the enabled strategy.
    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    public struct DAGPaths<G: IncidenceGraph, Weight: AdditiveArithmetic & Comparable>: ShortestPathAlgorithm, LongestPathAlgorithm, ShortestDistancesAlgorithm
    where G.VertexDescriptor: Hashable {
        public typealias Graph = G
        public typealias Distance = Weight

        public init(weight: CostDefinition<G, Weight>) { disabledTrait() }
        public var weight: CostDefinition<G, Weight> { disabledTrait() }

        public func shortestPath(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? { disabledTrait() }

        public func longestPath(
            from source: G.VertexDescriptor,
            to destination: G.VertexDescriptor,
            in graph: G,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<G.VertexDescriptor, G.EdgeDescriptor>? { disabledTrait() }

        public func shortestDistances<Map: MutablePropertyMap<G.VertexDescriptor, Weight?>>(
            from source: G.VertexDescriptor,
            in graph: G,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) -> Bool { disabledTrait() }
    }

    // Retain the existing public conformance for clients of DisabledAlgorithm.
    extension DisabledAlgorithm: LongestPathAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func longestPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension ShortestPathAlgorithm where Self: LongestPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func dag<G: IncidenceGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DAGPaths<G, W>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dag<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DAGPaths<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension LongestPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func dag<G: IncidenceGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DAGPaths<G, W>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dag<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DAGPaths<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable { disabledTrait() }
    }

    // Diagnose the missing trait even before the caller has checked the order.
    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension ShortestDistancesAlgorithm where Self: ShortestPathAlgorithm & LongestPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func dag<G: IncidenceGraph, W: AdditiveArithmetic & Comparable>(weight: CostDefinition<G, W>) -> Self
        where Self == DAGPaths<G, W>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dag<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DAGPaths<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable { disabledTrait() }
    }

    // A caller can supply and verify an order in Core without running a sort.
    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension TopologicalSortResult {
        @_alwaysEmitIntoClient
        public func generations<G: IncidenceGraph & VertexListGraph>(in graph: G) -> [[Vertex]]?
        where G.VertexDescriptor == Vertex { disabledTrait() }

        @_alwaysEmitIntoClient
        public func generationsResult<G: IncidenceGraph & VertexListGraph>(in graph: G) -> TopologicalGenerationsResult<Vertex>
        where G.VertexDescriptor == Vertex { disabledTrait() }

        @_alwaysEmitIntoClient
        public func longestPath<G: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            in graph: G,
            weight: CostDefinition<G, Weight>
        ) -> GraphPath<Vertex, G.EdgeDescriptor>? where G.VertexDescriptor == Vertex { disabledTrait() }

        @_alwaysEmitIntoClient
        public func transitiveReduction<G: IncidenceGraph & VertexListGraph>(in graph: G) -> FilteredGraphView<G>?
        where G.VertexDescriptor == Vertex, G.EdgeDescriptor: Hashable { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension TopologicallyOrderedGraph where VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func pathCounts<Count: FixedWidthInteger>(
            from source: VertexDescriptor,
            as type: Count.Type = Int.self
        ) -> [VertexDescriptor: Count]? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func checkedShortestDistances<W: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W]? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func checkedLongestDistances<W: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W]? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func longestPathSubgraph<W: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> FilteredGraphView<Self>? where EdgeDescriptor: Hashable { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension WeakComponentSequenceAlgorithm where Self: ConnectedComponentsAlgorithm {
        @_alwaysEmitIntoClient
        public static func dfs<Graph>() -> Self where Self == DisabledComponentAlgorithm<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension StrongComponentSequenceAlgorithm where Self: StronglyConnectedComponentsAlgorithm {
        @_alwaysEmitIntoClient
        public static func tarjan<Graph>() -> Self where Self == DisabledComponentAlgorithm<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Connectivity\" trait of swift-graphs in Package.swift.")
    extension LazyGraphQueries where Base: VertexListGraph, Base.VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func connectedComponents() -> LazyAlgorithmResults<[Base.VertexDescriptor], DisabledComponentAlgorithm<Base>.Event> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func stronglyConnectedComponents() -> LazyAlgorithmResults<[Base.VertexDescriptor], DisabledComponentAlgorithm<Base>.Event> { disabledTrait() }
    }
#endif
