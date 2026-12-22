#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    // MARK: - Matching

    extension DisabledAlgorithm: GeneralMatchingAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GeneralMatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension GeneralMatchingAlgorithm {
        public static func blossom<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_disfavoredOverload
        public func maximumMatching() -> GeneralMatchingResult<VertexDescriptor, EdgeDescriptor> { disabledTrait() }
    }

    extension DisabledAlgorithm: MatchingAlgorithm where Graph: BipartiteGraph & IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> MatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension MatchingAlgorithm {
        public static func hopcroftKarp<Graph>() -> Self where Self == DisabledAlgorithm<Graph, Never> { disabledTrait() }
        public static func hungarian<Graph, Cost: Numeric & Comparable>(
            minimizing cost: CostDefinition<Graph, Cost>
        ) -> Self where Self == DisabledAlgorithm<Graph, Cost> { disabledTrait() }
        public static func hungarian<Graph, Value: Numeric & Comparable>(
            maximizing value: CostDefinition<Graph, Value>
        ) -> Self where Self == DisabledAlgorithm<Graph, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension BipartiteGraph where Self: IncidenceGraph & VertexListGraph {
        public func maximumMatching() -> MatchingResult<VertexDescriptor, EdgeDescriptor> { disabledTrait() }
        public func maximumMatching(
            storingPartnersIn partners: inout some MutablePropertyMap<VertexDescriptor, VertexDescriptor?>
        ) -> Int { disabledTrait() }
    }

    // MARK: - Flow

    extension DisabledAlgorithm: MaxFlowAlgorithm
    where
        Graph: IncidenceGraph & EdgeListGraph & VertexListGraph,
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable,
        Value: AdditiveArithmetic & Comparable
    {
        public func maximumFlow(
            from source: Graph.VertexDescriptor,
            to sink: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> MaxFlowResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value> { disabledTrait() }
    }

    extension DisabledAlgorithm: MinimumCostFlowAlgorithm
    where
        Graph: IncidenceGraph & EdgeListGraph & VertexListGraph,
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable,
        Value: AdditiveArithmetic & Comparable & SignedNumeric
    {
        public func minimumCostFlow(
            from source: Graph.VertexDescriptor,
            to sink: Graph.VertexDescriptor,
            demand: Value?,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> MinimumCostFlowResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension MaxFlowAlgorithm {
        public static func dinic<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == DisabledAlgorithm<Graph, Flow> { disabledTrait() }
        public static func dinic<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        public static func edmondsKarp<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == DisabledAlgorithm<Graph, Flow> { disabledTrait() }
        public static func edmondsKarp<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        public static func fordFulkerson<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == DisabledAlgorithm<Graph, Flow> { disabledTrait() }
        public static func fordFulkerson<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension MinimumCostFlowAlgorithm {
        public static func successiveShortestPaths<Graph, Value>(
            capacity: CostDefinition<Graph, Value>,
            unitCost: CostDefinition<Graph, Value>
        ) -> Self where Self == DisabledAlgorithm<Graph, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        public func maximumFlow<Flow: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to sink: VertexDescriptor,
            capacity: CostDefinition<Self, Flow>
        ) -> MaxFlowResult<VertexDescriptor, EdgeDescriptor, Flow> { disabledTrait() }

        public func minimumCostFlow<Value: AdditiveArithmetic & Comparable & SignedNumeric>(
            from source: VertexDescriptor,
            to sink: VertexDescriptor,
            capacity: CostDefinition<Self, Value>,
            unitCost: CostDefinition<Self, Value>,
            demand: Value? = nil
        ) -> MinimumCostFlowResult<VertexDescriptor, EdgeDescriptor, Value> { disabledTrait() }

        public func minimumCut<Weight: Numeric & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumCutResult<VertexDescriptor, EdgeDescriptor, Weight>? { disabledTrait() }
    }

    // MARK: - Cuts and spanning trees

    extension DisabledAlgorithm: MinimumCutAlgorithm
    where
        Graph: IncidenceGraph & VertexListGraph,
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable,
        Value: Numeric & Comparable
    {
        public func minimumCut(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> MinimumCutResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value>? { disabledTrait() }
    }

    extension DisabledAlgorithm: SpanningTreeEdgesAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func spanningTreeEdges(in graph: Graph) -> AlgorithmResults<Graph.EdgeDescriptor, Never> { disabledTrait() }
    }

    extension DisabledAlgorithm: MinimumSpanningTreeAlgorithm, MinimumSpanningForestAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func minimumSpanningForest(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> MinimumSpanningForest<Graph, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension MinimumCutAlgorithm {
        public static func stoerWagner<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func stoerWagner<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension MinimumSpanningTreeAlgorithm {
        public static func boruvka<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func boruvka<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        public static func kruskal<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func kruskal<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        public static func prim<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func prim<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        public static func prim<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>,
            startVertex: Graph.VertexDescriptor
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func prim<Graph: EdgeValuedGraph>(startVertex: Graph.VertexDescriptor) -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func startingAt(_ vertex: Graph.VertexDescriptor) -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable {
        public func minimumSpanningTree<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumSpanningTree<Self, Weight>? { disabledTrait() }
        public func minimumSpanningForest<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumSpanningForest<Self, Weight> { disabledTrait() }
        public func cheapestNetwork<Weight: NonnegativeWeight>(
            connecting places: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, Weight>,
            using strategy: ConnectingNetworkStrategy = .automatic
        ) -> ConnectingNetwork<VertexDescriptor, EdgeDescriptor, Weight.Distance>? { disabledTrait() }
    }
#endif
