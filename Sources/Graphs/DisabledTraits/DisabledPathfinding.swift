#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    // MARK: - Best-first traversal

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension TraversalAlgorithm where Graph.VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public static func bestFirst<Graph, HScore>(
            heuristic: Heuristic<Graph, HScore>
        ) -> Self where Self == BestFirstTraversal<Graph, HScore> { disabledTrait() }
    }

    // Keep the traversal separate from DisabledAlgorithm's search factories and preserve typed selectors.
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct BestFirstTraversal<Graph: IncidenceGraph, HScore: AdditiveArithmetic & Comparable>: TraversalAlgorithm
    where Graph.VertexDescriptor: Hashable {
        // A handler can match an A* event directly or use a selector.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: VertexExaminedEvent, EdgeExaminedEvent, EdgeRelaxedEvent {
            case vertexExamined(Graph.VertexDescriptor)
            case edgeExamined(Graph.EdgeDescriptor)
            case edgeRelaxed(EdgeRelaxation<Graph.EdgeDescriptor, UInt>)
            case edgeNotRelaxed(Graph.EdgeDescriptor)
            case vertexFinished(Graph.VertexDescriptor)

            public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? { disabledTrait() }
            public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? { disabledTrait() }
            public static func relaxation(from event: Self) -> EdgeRelaxation<Graph.EdgeDescriptor, UInt>? { disabledTrait() }
        }

        public init(heuristic: Heuristic<Graph, HScore>) { disabledTrait() }
        public var heuristic: Heuristic<Graph, HScore> { disabledTrait() }

        public func traverse(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> { disabledTrait() }
    }

    // MARK: - Shortest paths

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm {
        @_alwaysEmitIntoClient
        public func withinCost(_ limit: Value) -> Self { disabledTrait() }
        @_alwaysEmitIntoClient
        public func stoppingAfterExpanding(_ limit: Int) -> Self { disabledTrait() }
    }

    extension DisabledAlgorithm: SingleSourceShortestPathAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct PathExtension<Vertex, Edge> {
        public let from: Vertex
        public let to: Vertex
        public let previousEdge: Edge?
        public let edge: Edge
        public let depth: Int
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct DepthFirstAllPaths<Graph: IncidenceGraph>: AllPathsAlgorithm where Graph.VertexDescriptor: Hashable {
        public init(maxLength: Int? = nil) { disabledTrait() }

        public func allowingTraversal(_ rule: @escaping (PathExtension<Graph.VertexDescriptor, Graph.EdgeDescriptor>) -> Bool) -> Self {
            disabledTrait()
        }

        public func allPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        ) -> EmptyCollection<GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>> { disabledTrait() }
    }

    extension DisabledAlgorithm: AllPathsAlgorithm where Graph: IncidenceGraph {
        public func allPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        )
            -> AlgorithmResults<GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>, Never>
        { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension AllPathsAlgorithm {
        @_alwaysEmitIntoClient
        public static func dfs<G>(maxLength: Int? = nil) -> Self where Self == DepthFirstAllPaths<G>, Graph == G { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func depthFirst<G>(maxLength: Int? = nil) -> Self where Self == DepthFirstAllPaths<G>, Graph == G { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func yen<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W.Distance> { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func yen<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload.Distance>, G.Payload: NonnegativeWeight { disabledTrait() }
    }

    extension DisabledAlgorithm: ShortestPathSequenceAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func shortestPathSequence(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph
        )
            -> AlgorithmResults<GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>, Never>
        { disabledTrait() }
    }

    extension DisabledAlgorithm: KShortestPathsAlgorithm where Graph: IncidenceGraph, Value: AdditiveArithmetic & Comparable {
        public func kShortestPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            k: Int,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] { disabledTrait() }
    }

    extension DisabledAlgorithm: StopRouteAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func shortestRoute(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor?,
            visiting stops: some Sequence<Graph.VertexDescriptor>,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> StopRoute<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension StopRouteAlgorithm {
        @_alwaysEmitIntoClient
        public static func heldKarp<Search: SearchAlgorithm>(using search: Search) -> Self
        where
            Self == DisabledAlgorithm<Search.Graph, Search.SearchSequence.Element.SettledDistance>,
            Search.Graph.VertexDescriptor: Hashable,
            Search.SearchSequence: SettledSearch,
            Search.SearchSequence.Element.Vertex == Search.Graph.VertexDescriptor,
            Search.SearchSequence.Element.Edge == Search.Graph.EdgeDescriptor,
            Search.SearchSequence.Element.SettledDistance: AdditiveArithmetic & Comparable
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func heldKarp<Graph: IncidenceGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func heldKarp<Graph: IncidenceGraph & EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func twoOpt<Search: SearchAlgorithm>(using search: Search) -> Self
        where
            Self == DisabledAlgorithm<Search.Graph, Search.SearchSequence.Element.SettledDistance>,
            Search.Graph.VertexDescriptor: Hashable,
            Search.SearchSequence: SettledSearch,
            Search.SearchSequence.Element.Vertex == Search.Graph.VertexDescriptor,
            Search.SearchSequence.Element.Edge == Search.Graph.EdgeDescriptor,
            Search.SearchSequence.Element.SettledDistance: AdditiveArithmetic & Comparable
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func twoOpt<Graph: IncidenceGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func twoOpt<Graph: IncidenceGraph & EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
    }

    extension DisabledAlgorithm: ShortestPathsForAllPairsAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func shortestPathsForAllPairs(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> AllPairsShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestDistanceAlgorithm {
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func spfa<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func spfa<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight.Distance>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight, HScore, FScore: Comparable>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore: Comparable>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestDistancesAlgorithm {
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func spfa<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func spfa<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func dial<Graph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<Graph, Int>
        ) -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
        @_disfavoredOverload
        @_alwaysEmitIntoClient
        public static func dial<Graph: EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<Graph, Int>, Graph.Payload == Int { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight.Distance>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph, Weight: NonnegativeWeight, HScore, FScore: Comparable>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore: Comparable>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func spfa<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func spfa<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func bidirectionalDijkstra<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func bidirectionalDijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension SingleSourceShortestPathAlgorithm {
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func spfa<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func spfa<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension KShortestPathsAlgorithm {
        @_alwaysEmitIntoClient
        public static func yen<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func yen<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathsForAllPairsAlgorithm {
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Graph, Weight>
        ) -> DisabledAlgorithm<Graph, Weight> where Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Weight>>, Graph.VertexDescriptor: Hashable {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public static func bellmanFord<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<Graph, Graph.Payload>
        where
            Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Graph.Payload>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: AdditiveArithmetic & Comparable
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func spfa<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Graph, Weight>
        ) -> DisabledAlgorithm<Graph, Weight> where Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Weight>>, Graph.VertexDescriptor: Hashable {
            disabledTrait()
        }
        @_alwaysEmitIntoClient
        public static func spfa<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<Graph, Graph.Payload>
        where
            Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Graph.Payload>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: AdditiveArithmetic & Comparable
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: IncidenceGraph & VertexListGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> DisabledAlgorithm<Graph, Weight.Distance>
        where Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Weight.Distance>>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<Graph, Graph.Payload.Distance>
        where
            Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Graph.Payload.Distance>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph & VertexListGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> DisabledAlgorithm<G, Int> where Self == RepeatedSingleSource<DisabledAlgorithm<G, Int>>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> DisabledAlgorithm<G, Int>
        where Self == RepeatedSingleSource<DisabledAlgorithm<G, Int>>, G.VertexDescriptor: Hashable, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph>(
            weight: CostDefinition<G, Int>
        ) -> DisabledAlgorithm<G, Int> where Self == RepeatedSingleSource<DisabledAlgorithm<G, Int>>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<G, Int>
        where Self == RepeatedSingleSource<DisabledAlgorithm<G, Int>>, G.VertexDescriptor: Hashable, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> DisabledAlgorithm<Graph, Weight.Distance>
        where Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Weight.Distance>>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<Graph, Graph.Payload.Distance>
        where
            Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Graph.Payload.Distance>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func floydWarshall<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func floydWarshall<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func johnson<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func johnson<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: BidirectionalGraph & VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func contractionHierarchy<EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Self, EdgeWeight>,
            vertexRank: ((VertexDescriptor) -> Int)? = nil
        ) -> ContractionHierarchy<Self, EdgeWeight> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct ContractionHierarchy<G: BidirectionalGraph & VertexListGraph, EdgeWeight: NonnegativeWeight>
    where G.VertexDescriptor: Hashable {
        public typealias Weight = EdgeWeight.Distance
        public typealias Vertex = G.VertexDescriptor
        public typealias Edge = G.EdgeDescriptor

        public static func prepare(
            graph: G,
            weight: CostDefinition<G, EdgeWeight>,
            vertexRank: ((Vertex) -> Int)? = nil
        ) -> Self { disabledTrait() }

        public func shortestPath(from source: Vertex, to destination: Vertex) -> GraphPath<Vertex, Edge>? { disabledTrait() }
        public func shortestDistance(from source: Vertex, to destination: Vertex) -> Weight? { disabledTrait() }
    }

    /// Estimates the remaining distance for A*.
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct Heuristic<Graph: Graphs.Graph, EstimatedCost> {
        public init(estimatedCost: @escaping (Graph.VertexDescriptor, Graph) -> EstimatedCost) {}
        public static func uniform(_ value: EstimatedCost) -> Self { disabledTrait() }
        public static func distance(
            to destination: Graph.VertexDescriptor,
            using distance: DistanceAlgorithm<Graph.VertexDescriptor, EstimatedCost>
        ) -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension Heuristic where Graph: PropertyGraph {
        @_alwaysEmitIntoClient
        public static func euclideanDistance<Coordinate: SIMD>(
            to destination: Graph.VertexDescriptor,
            of coordinates: @escaping (Graph.VertexProperties) -> Coordinate
        ) -> Self where EstimatedCost == Coordinate.Scalar, Coordinate.Scalar: FloatingPoint { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func manhattanDistance<Coordinate: SIMD>(
            to destination: Graph.VertexDescriptor,
            of coordinates: @escaping (Graph.VertexProperties) -> Coordinate
        ) -> Self where EstimatedCost == Coordinate.Scalar, Coordinate.Scalar: FloatingPoint { disabledTrait() }
    }

    extension DisabledAlgorithm: SingleSourceAllShortestPathsAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> ShortestPathsWithAllPredecessors<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value> { disabledTrait() }
    }

    extension DisabledAlgorithm: AllShortestPathsAlgorithm, AllShortestPathsUntilAlgorithm
    where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func allShortestPaths(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm {
        @_alwaysEmitIntoClient
        public func recordingAllPredecessors() -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension AllShortestPathsAlgorithm {
        @_alwaysEmitIntoClient
        public static func backtrackingDijkstra<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W.Distance>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func backtrackingDijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload.Distance>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.VertexDescriptor: Hashable, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.VertexDescriptor: Hashable, G.Payload == Int { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W.Distance>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func uniformCostSearch<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload.Distance>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W.Distance>, G.VertexDescriptor: Hashable { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func dijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload.Distance>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func shortestDistance<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestDistance<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            until isGoal: (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestDistances<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W.Distance] { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestDistances<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W.Distance] { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestPath<Weight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestRoute<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor? = nil,
            visiting stops: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, Weight>
        ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Weight.Distance>? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestRoute(
            from source: VertexDescriptor,
            to destination: VertexDescriptor? = nil,
            visiting stops: some Sequence<VertexDescriptor>
        ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Int>? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestPath<Weight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestPath<Weight>(
            from source: VertexDescriptor,
            until condition: @escaping (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestPathSequence<Weight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> AlgorithmResults<GraphPath<VertexDescriptor, EdgeDescriptor>, Never> { disabledTrait() }

        @_alwaysEmitIntoClient
        public func allShortestPaths<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            until condition: @escaping (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, Weight>
        ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] { disabledTrait() }

        @_alwaysEmitIntoClient
        public func allShortestPaths<Weight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] { disabledTrait() }

        @_alwaysEmitIntoClient
        public func allPaths(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            maxLength: Int? = nil
        ) -> EmptyCollection<GraphPath<VertexDescriptor, EdgeDescriptor>> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func kShortestPaths<Weight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            k: Int,
            weight: CostDefinition<Self, Weight>
        ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        @_alwaysEmitIntoClient
        public func shortestPaths<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> SingleSourceShortestPaths<VertexDescriptor, EdgeDescriptor, Weight.Distance> { disabledTrait() }

        @_alwaysEmitIntoClient
        public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, Weight> { disabledTrait() }
    }

    // The Analysis trait declares these with its own message when it is disabled too.
    #if GRAPHS_ANALYSIS
        @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
        extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
            @_alwaysEmitIntoClient
            public func eccentricities<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Eccentricities<VertexDescriptor, W.Distance> {
                disabledTrait()
            }
            @_alwaysEmitIntoClient
            public func eccentricity<W: NonnegativeWeight>(of source: VertexDescriptor, weight: CostDefinition<Self, W>) -> Cost<W.Distance>? {
                disabledTrait()
            }
            @_alwaysEmitIntoClient
            public func radius<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Cost<W.Distance>? { disabledTrait() }
            @_alwaysEmitIntoClient
            public func diameter<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Cost<W.Distance>? { disabledTrait() }
        }
    #endif
#endif

#if GRAPHS_USES_TRAITS && (!GRAPHS_PATHFINDING || !GRAPHS_GRID_GRAPH)
    @available(*, unavailable, message: "Grid heuristics require the \"GridGraph\" and \"Pathfinding\" traits of swift-graphs.")
    extension Heuristic where Graph.VertexDescriptor == GridGraph.Vertex {
        @_alwaysEmitIntoClient
        public static func manhattanDistance(to destination: GridGraph.Vertex) -> Self where EstimatedCost == UInt { disabledTrait() }
        @_alwaysEmitIntoClient
        public static func euclideanDistance(to destination: GridGraph.Vertex) -> Self where EstimatedCost == Double { disabledTrait() }
    }
#endif
