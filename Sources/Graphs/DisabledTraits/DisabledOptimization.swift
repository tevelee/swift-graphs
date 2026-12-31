#if GRAPHS_USES_TRAITS && !GRAPHS_OPTIMIZATION
    // MARK: - Matching

    extension DisabledAlgorithm: GeneralMatchingAlgorithm where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable {
        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> GeneralMatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }
    }

    // Share the selectors with the solvers so observed calls can infer each event payload before reporting the missing trait.
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    public struct EdmondsBlossom<Graph: VertexListGraph & IncidenceGraph>: GeneralMatchingAlgorithm, Sendable where Graph.VertexDescriptor: Hashable {
        // These events only support type checking. Indirection reduces the code needed
        // to copy their generic payloads when the algorithm is unavailable.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public indirect enum Event: HasEventCases, VertexExaminedEvent {
            public typealias Cases = EventCases
            case vertexExamined(Graph.VertexDescriptor)
            case blossomContracted(Graph.VertexDescriptor)
            case matchingAugmented(Int)

            public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? { disabledTrait() }
        }

        public init() { disabledTrait() }

        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GeneralMatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension GeneralMatchingAlgorithm {
        @_alwaysEmitIntoClient
        public static func blossom<Graph>() -> Self where Self == EdmondsBlossom<Graph> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension VertexListGraph where Self: IncidenceGraph, VertexDescriptor: Hashable {
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public func maximumMatching() -> GeneralMatchingResult<VertexDescriptor, EdgeDescriptor> { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public func maximumMatching(
            storingPartnersIn partners: inout some MutablePropertyMap<VertexDescriptor, VertexDescriptor?>
        ) -> Int { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    public struct Hungarian<Graph: BipartiteGraph & IncidenceGraph, Cost: Numeric & Comparable>: MatchingAlgorithm
    where Graph.VertexDescriptor: Hashable {
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public indirect enum Event: HasEventCases, VertexExaminedEvent, EdgeExaminedEvent {
            public typealias Cases = EventCases
            case vertexExamined(Vertex)
            case edgeExamined(Edge)
            case alternatingPathFound([Edge])

            public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? { disabledTrait() }
            public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? { disabledTrait() }
        }

        public init(cost: CostDefinition<Graph, Cost>) { disabledTrait() }
        public var cost: CostDefinition<Graph, Cost> { disabledTrait() }

        public static func minimizing(_ cost: CostDefinition<Graph, Cost>) -> Self { disabledTrait() }
        public static func maximizing(_ value: CostDefinition<Graph, Cost>) -> Self { disabledTrait() }

        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }
    }

    extension DisabledAlgorithm: MatchingAlgorithm where Graph: BipartiteGraph & IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> MatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    public struct HopcroftKarp<Graph: BipartiteGraph & IncidenceGraph>: MatchingAlgorithm, Sendable where Graph.VertexDescriptor: Hashable {
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public indirect enum Event: HasEventCases, VertexExaminedEvent, EdgeExaminedEvent {
            public typealias Cases = EventCases
            case vertexExamined(Vertex)
            case edgeExamined(Edge)
            case augmentingPathFound([Edge])
            case matchingAugmentationStarted([Edge])
            case matchingUpdated(MatchingUpdate)
            case iterationStarted(Int)

            public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? { disabledTrait() }
            public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? { disabledTrait() }
        }

        public init() { disabledTrait() }

        public func maximumMatching(
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> MatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }

        public func maximumMatching(
            in graph: Graph,
            storingPartnersIn partners: inout some MutablePropertyMap<Vertex, Vertex?>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Int { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension MatchingAlgorithm {
        @_alwaysEmitIntoClient
        public static func hopcroftKarp<Graph>() -> Self where Self == HopcroftKarp<Graph> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func hungarian<Graph, Cost: Numeric & Comparable>(
            minimizing cost: CostDefinition<Graph, Cost>
        ) -> Self where Self == Hungarian<Graph, Cost> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func hungarian<Graph, Value: Numeric & Comparable>(
            maximizing value: CostDefinition<Graph, Value>
        ) -> Self where Self == Hungarian<Graph, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension BipartiteGraph where Self: IncidenceGraph {
        @_alwaysEmitIntoClient
        public func maximumMatching() -> MatchingResult<VertexDescriptor, EdgeDescriptor> { disabledTrait() }
        @_alwaysEmitIntoClient
        public func maximumMatching(
            storingPartnersIn partners: inout some MutablePropertyMap<VertexDescriptor, VertexDescriptor?>
        ) -> Int { disabledTrait() }
    }

    // MARK: - Flow

    extension DisabledAlgorithm: MaximumFlowAlgorithm
    where
        Graph: IncidenceGraph & VertexListGraph,
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable,
        Value: AdditiveArithmetic & Comparable
    {
        public func maximumFlow(
            from source: Graph.VertexDescriptor,
            to sink: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> MaximumFlowResult<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value> { disabledTrait() }
    }

    extension DisabledAlgorithm: MinimumCostFlowAlgorithm
    where
        Graph: IncidenceGraph & VertexListGraph,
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

    // Each strategy needs its own event type for observed calls. The selectors and payloads
    // are shared with the enabled strategies so both configurations infer the same types.
    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    public struct Dinic<Graph: IncidenceGraph & VertexListGraph, Flow: AdditiveArithmetic & Comparable>: MaximumFlowAlgorithm
    where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
        // These events only support type checking. Indirection reduces the code needed
        // to copy their generic payloads when the algorithm is unavailable.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public indirect enum Event: HasEventCases, EdgeExaminedEvent {
            public typealias Cases = EventCases
            case edgeExamined(EdgeExamination)
            case pathAugmentationStarted(PathAugmentation)
            case flowUpdated(FlowUpdate)
            case levelGraphBuildStarted
            case blockingFlowSearchStarted
            case levelAssigned(LevelAssignment)
            case edgeBlocked(Edge)

            public static func examinedEdge(from event: Self) -> EdgeExamination? { disabledTrait() }
        }

        public init(capacity: CostDefinition<Graph, Flow>) { disabledTrait() }

        public func maximumFlow(
            from source: Vertex,
            to sink: Vertex,
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> MaximumFlowResult<Vertex, Edge, Flow> { disabledTrait() }

        public func maximumFlow(
            from source: Vertex,
            to sink: Vertex,
            in graph: Graph,
            storingEdgeFlowsIn flows: inout some MutablePropertyMap<Edge, Flow>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Flow { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    public struct EdmondsKarp<Graph: IncidenceGraph & VertexListGraph, Flow: AdditiveArithmetic & Comparable>: MaximumFlowAlgorithm
    where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public indirect enum Event: HasEventCases, EdgeExaminedEvent {
            public typealias Cases = EventCases
            case edgeExamined(EdgeExamination)
            case pathAugmentationStarted(PathAugmentation)
            case flowUpdated(FlowUpdate)
            case pathSearchStarted(PathSearch)
            case levelAssigned(LevelAssignment)

            public static func examinedEdge(from event: Self) -> EdgeExamination? { disabledTrait() }
        }

        public init(capacity: CostDefinition<Graph, Flow>) { disabledTrait() }

        public func maximumFlow(
            from source: Vertex,
            to sink: Vertex,
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> MaximumFlowResult<Vertex, Edge, Flow> { disabledTrait() }

        public func maximumFlow(
            from source: Vertex,
            to sink: Vertex,
            in graph: Graph,
            storingEdgeFlowsIn flows: inout some MutablePropertyMap<Edge, Flow>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Flow { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    public struct FordFulkerson<Graph: IncidenceGraph & VertexListGraph, Flow: AdditiveArithmetic & Comparable>: MaximumFlowAlgorithm
    where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public indirect enum Event: HasEventCases, EdgeExaminedEvent {
            public typealias Cases = EventCases
            case edgeExamined(EdgeExamination)
            case pathAugmentationStarted(PathAugmentation)
            case flowUpdated(FlowUpdate)
            case pathSearchStarted(PathSearch)

            public static func examinedEdge(from event: Self) -> EdgeExamination? { disabledTrait() }
        }

        public init(capacity: CostDefinition<Graph, Flow>) { disabledTrait() }

        public struct AugmentingPathSearch {
            public static func bfs() -> Self { disabledTrait() }
            public static func dfs() -> Self where Flow: BinaryInteger { disabledTrait() }
        }

        public func augmentingPaths(using search: AugmentingPathSearch) -> Self { disabledTrait() }

        public func maximumFlow(
            from source: Vertex,
            to sink: Vertex,
            in graph: Graph,
            observation: AlgorithmObservation<Event>? = nil
        ) -> MaximumFlowResult<Vertex, Edge, Flow> { disabledTrait() }

        public func maximumFlow(
            from source: Vertex,
            to sink: Vertex,
            in graph: Graph,
            storingEdgeFlowsIn flows: inout some MutablePropertyMap<Edge, Flow>,
            observation: AlgorithmObservation<Event>? = nil
        ) -> Flow { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension MaximumFlowAlgorithm {
        @_alwaysEmitIntoClient
        public static func dinic<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == Dinic<Graph, Flow> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dinic<Graph: EdgeValuedGraph>() -> Self where Self == Dinic<Graph, Graph.Payload> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func edmondsKarp<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == EdmondsKarp<Graph, Flow> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func edmondsKarp<Graph: EdgeValuedGraph>() -> Self where Self == EdmondsKarp<Graph, Graph.Payload> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func fordFulkerson<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == FordFulkerson<Graph, Flow> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func fordFulkerson<Graph: EdgeValuedGraph>() -> Self where Self == FordFulkerson<Graph, Graph.Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    public struct SuccessiveShortestPaths<
        Graph: IncidenceGraph & VertexListGraph,
        Value: AdditiveArithmetic & Comparable & SignedNumeric
    >: MinimumCostFlowAlgorithm
    where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
        public init(capacity: CostDefinition<Graph, Value>, unitCost: CostDefinition<Graph, Value>) { disabledTrait() }

        public func minimumCostFlow(
            from source: Vertex,
            to sink: Vertex,
            demand: Value?,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MinimumCostFlowResult<Vertex, Edge, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension MinimumCostFlowAlgorithm {
        @_alwaysEmitIntoClient
        public static func successiveShortestPaths<Graph, Value>(
            capacity: CostDefinition<Graph, Value>,
            unitCost: CostDefinition<Graph, Value>
        ) -> Self where Self == SuccessiveShortestPaths<Graph, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func maximumFlow<Flow: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to sink: VertexDescriptor,
            capacity: CostDefinition<Self, Flow>
        ) -> MaximumFlowResult<VertexDescriptor, EdgeDescriptor, Flow> { disabledTrait() }

        @_alwaysEmitIntoClient
        public func maximumFlow<Flow: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to sink: VertexDescriptor,
            capacity: CostDefinition<Self, Flow>,
            storingEdgeFlowsIn flows: inout some MutablePropertyMap<EdgeDescriptor, Flow>
        ) -> Flow { disabledTrait() }

        @_alwaysEmitIntoClient
        public func minimumCostFlow<Value: AdditiveArithmetic & Comparable & SignedNumeric>(
            from source: VertexDescriptor,
            to sink: VertexDescriptor,
            capacity: CostDefinition<Self, Value>,
            unitCost: CostDefinition<Self, Value>,
            demand: Value? = nil
        ) -> MinimumCostFlowResult<VertexDescriptor, EdgeDescriptor, Value> { disabledTrait() }

        @_alwaysEmitIntoClient
        public func minimumCut<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumCutResult<VertexDescriptor, EdgeDescriptor, Weight>? { disabledTrait() }
    }

    // MARK: - Cuts and spanning trees

    extension DisabledAlgorithm: MinimumCutAlgorithm
    where
        Graph: IncidenceGraph & VertexListGraph,
        Graph.VertexDescriptor: Hashable,
        Graph.EdgeDescriptor: Hashable,
        Value: AdditiveArithmetic & Comparable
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
        @_alwaysEmitIntoClient
        public static func stoerWagner<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func stoerWagner<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension MinimumSpanningTreeAlgorithm {
        @_alwaysEmitIntoClient
        public static func boruvka<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func boruvka<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func kruskal<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func kruskal<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func prim<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func prim<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        @_alwaysEmitIntoClient
        public func startingAt(_ vertex: Graph.VertexDescriptor) -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Optimization\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func minimumSpanningTree<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumSpanningTree<Self, Weight>? { disabledTrait() }
        @_alwaysEmitIntoClient
        public func minimumSpanningForest<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> MinimumSpanningForest<Self, Weight> { disabledTrait() }
    }
#endif
