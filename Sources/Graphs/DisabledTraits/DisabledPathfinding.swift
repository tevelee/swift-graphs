#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    // MARK: - Shortest paths

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension DisabledAlgorithm {
        public func withinCost(_ limit: Value) -> Self { disabledTrait() }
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
        @_disfavoredOverload
        public static func yen<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W.Distance> { disabledTrait() }
        @_disfavoredOverload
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
        public static func heldKarp<Search: SearchAlgorithm>(using search: Search) -> Self
        where
            Self == DisabledAlgorithm<Search.Graph, Search.SearchSequence.Element.SettledDistance>,
            Search.Graph.VertexDescriptor: Hashable,
            Search.SearchSequence: SettledSearch,
            Search.SearchSequence.Element.Vertex == Search.Graph.VertexDescriptor,
            Search.SearchSequence.Element.Edge == Search.Graph.EdgeDescriptor,
            Search.SearchSequence.Element.SettledDistance: AdditiveArithmetic & Comparable
        { disabledTrait() }
        public static func heldKarp<Graph: IncidenceGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        public static func heldKarp<Graph: IncidenceGraph & EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        public static func twoOpt<Search: SearchAlgorithm>(using search: Search) -> Self
        where
            Self == DisabledAlgorithm<Search.Graph, Search.SearchSequence.Element.SettledDistance>,
            Search.Graph.VertexDescriptor: Hashable,
            Search.SearchSequence: SettledSearch,
            Search.SearchSequence.Element.Vertex == Search.Graph.VertexDescriptor,
            Search.SearchSequence.Element.Edge == Search.Graph.EdgeDescriptor,
            Search.SearchSequence.Element.SettledDistance: AdditiveArithmetic & Comparable
        { disabledTrait() }
        public static func twoOpt<Graph: IncidenceGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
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
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        public static func bellmanFord<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func bellmanFord<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        public static func spfa<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func spfa<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func aStar<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight.Distance>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func aStar<Graph, Weight: NonnegativeWeight, HScore, FScore: Comparable>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore: Comparable>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestDistancesAlgorithm {
        public static func bellmanFord<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func bellmanFord<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        public static func spfa<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func spfa<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        @_disfavoredOverload
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        @_disfavoredOverload
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        @_disfavoredOverload
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        @_disfavoredOverload
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        @_disfavoredOverload
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        @_disfavoredOverload
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        @_disfavoredOverload
        public static func dial<Graph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<Graph, Int>
        ) -> Self where Self == DisabledAlgorithm<Graph, Int> { disabledTrait() }
        @_disfavoredOverload
        public static func dial<Graph: EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<Graph, Int>, Graph.Payload == Int { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathAlgorithm {
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func aStar<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight.Distance>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func aStar<Graph, Weight: NonnegativeWeight, HScore, FScore: Comparable>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore: Comparable>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func bellmanFord<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func bellmanFord<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        public static func spfa<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func spfa<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: AdditiveArithmetic { disabledTrait() }
        public static func bidirectionalDijkstra<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func bidirectionalDijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension SingleSourceShortestPathAlgorithm {
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where
            Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        public static func bellmanFord<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func bellmanFord<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        public static func spfa<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func spfa<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension KShortestPathsAlgorithm {
        public static func yen<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func yen<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathsForAllPairsAlgorithm {
        public static func bellmanFord<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Graph, Weight>
        ) -> DisabledAlgorithm<Graph, Weight> where Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Weight>>, Graph.VertexDescriptor: Hashable {
            disabledTrait()
        }
        public static func bellmanFord<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<Graph, Graph.Payload>
        where
            Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Graph.Payload>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: AdditiveArithmetic & Comparable
        { disabledTrait() }
        public static func spfa<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Graph, Weight>
        ) -> DisabledAlgorithm<Graph, Weight> where Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Weight>>, Graph.VertexDescriptor: Hashable {
            disabledTrait()
        }
        public static func spfa<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<Graph, Graph.Payload>
        where
            Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Graph.Payload>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: AdditiveArithmetic & Comparable
        { disabledTrait() }
        public static func uniformCostSearch<Graph: IncidenceGraph & VertexListGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> DisabledAlgorithm<Graph, Weight.Distance>
        where Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Weight.Distance>>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        public static func uniformCostSearch<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<Graph, Graph.Payload.Distance>
        where
            Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Graph.Payload.Distance>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        public static func dial<G: IncidenceGraph & VertexListGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> DisabledAlgorithm<G, Int> where Self == RepeatedSingleSource<DisabledAlgorithm<G, Int>>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func dial<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> DisabledAlgorithm<G, Int>
        where Self == RepeatedSingleSource<DisabledAlgorithm<G, Int>>, G.VertexDescriptor: Hashable, G.Payload == Int { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph>(
            weight: CostDefinition<G, Int>
        ) -> DisabledAlgorithm<G, Int> where Self == RepeatedSingleSource<DisabledAlgorithm<G, Int>>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<G, Int>
        where Self == RepeatedSingleSource<DisabledAlgorithm<G, Int>>, G.VertexDescriptor: Hashable, G.Payload == Int { disabledTrait() }
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> DisabledAlgorithm<Graph, Weight.Distance>
        where Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Weight.Distance>>, Graph.VertexDescriptor: Hashable { disabledTrait() }
        public static func dijkstra<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> DisabledAlgorithm<Graph, Graph.Payload.Distance>
        where
            Self == RepeatedSingleSource<DisabledAlgorithm<Graph, Graph.Payload.Distance>>,
            Graph.VertexDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        { disabledTrait() }
        public static func floydWarshall<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func floydWarshall<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
        public static func johnson<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func johnson<Graph: EdgeValuedGraph>() -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload> { disabledTrait() }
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
        public static func euclideanDistance<Coordinate: SIMD>(
            to destination: Graph.VertexDescriptor,
            of coordinates: @escaping (Graph.VertexProperties) -> Coordinate
        ) -> Self where EstimatedCost == Coordinate.Scalar, Coordinate.Scalar: FloatingPoint { disabledTrait() }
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
        public func recordingAllPredecessors() -> Self { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension AllShortestPathsAlgorithm {
        public static func backtrackingDijkstra<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W.Distance>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func backtrackingDijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload.Distance>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight { disabledTrait() }
        public static func dial<G: IncidenceGraph>(maximumEdgeWeight: Int, weight: CostDefinition<G, Int>) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.VertexDescriptor: Hashable, G.Payload == Int { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph>(weight: CostDefinition<G, Int>) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.VertexDescriptor: Hashable, G.Payload == Int { disabledTrait() }
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W.Distance>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func uniformCostSearch<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload.Distance>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight { disabledTrait() }
        public static func dijkstra<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == DisabledAlgorithm<G, W.Distance>, G.VertexDescriptor: Hashable { disabledTrait() }
        public static func dijkstra<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, G.Payload.Distance>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight { disabledTrait() }
    }

    // MARK: - Searches

    extension DisabledAlgorithm: SearchAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> EmptyCollection<Graph.VertexDescriptor> { disabledTrait() }
    }

    // A weighted search needs visits carrying the selected distance type.
    // Keep that diagnostic separate from the published EmptyCollection result.
    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    public struct DisabledSearch<Graph: IncidenceGraph, Distance>: MultiSourceSearchAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public typealias Visits = MultiSourceVisits<BreadthFirstSearchVisits<Graph>, Distance>
        public typealias Event = Visits.Event

        private init() {}

        public func withinCost(_ limit: Distance) -> Self { disabledTrait() }
        public func stoppingAfterExpanding(_ limit: Int) -> Self { disabledTrait() }

        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Visits { disabledTrait() }

        public func search(
            fromAnyOf sources: [Graph.VertexDescriptor],
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> MultiSourceVisits<Visits, Distance> { disabledTrait() }

        public func shortestDistances<Map: MutablePropertyMap<Graph.VertexDescriptor, Distance?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout Map,
            observation: AlgorithmObservation<Event>?
        ) -> Bool { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension SearchAlgorithm where Graph.VertexDescriptor: Hashable {
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledSearch<G, Int> { disabledTrait() }
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledSearch<G, Int>, G.Payload == Int { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledSearch<G, Int> { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self where Self == DisabledSearch<G, Int>, G.Payload == Int { disabledTrait() }
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledSearch<Graph, Weight.Distance> { disabledTrait() }
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func aStar<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight.Distance>
        ) -> Self where Self == DisabledSearch<Graph, Weight.Distance> { disabledTrait() }
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == DisabledSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func aStar<Graph, Weight: NonnegativeWeight, HScore, FScore: Comparable>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledSearch<Graph, Weight.Distance> { disabledTrait() }
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore: Comparable>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledSearch<Graph, Weight.Distance> { disabledTrait() }
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledSearch<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    extension DisabledAlgorithm: SearchTreeAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func searchTree(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> IndexedRootedTree<Graph>? { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension SearchAlgorithm {
        public static func dial<G: IncidenceGraph>(
            maximumEdgeWeight: Int,
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        public static func dial<G: IncidenceGraph & EdgeValuedGraph>(maximumEdgeWeight: Int) -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph>(
            weight: CostDefinition<G, Int>
        ) -> Self where Self == DisabledAlgorithm<G, Int> { disabledTrait() }
        public static func zeroOneBFS<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<G, Int>, G.Payload == Int { disabledTrait() }
        public static func dijkstra<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func aStar<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight.Distance>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func aStar<Graph, Weight: NonnegativeWeight, HScore, FScore: Comparable>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore: Comparable>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
        public static func uniformCostSearch<Graph, Weight: NonnegativeWeight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight.Distance> { disabledTrait() }
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where Self == DisabledAlgorithm<Graph, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        public func shortestDistance<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? { disabledTrait() }

        public func shortestDistance<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            until isGoal: (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, W>
        ) -> W.Distance? { disabledTrait() }

        public func shortestDistances<W: NonnegativeWeight>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W.Distance] { disabledTrait() }

        public func shortestDistances<W: NonnegativeWeight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, W>
        ) -> [VertexDescriptor: W.Distance] { disabledTrait() }

        public func shortestPath<Weight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        public func shortestRoute<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor? = nil,
            visiting stops: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, Weight>
        ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Weight.Distance>? { disabledTrait() }

        public func shortestRoute(
            from source: VertexDescriptor,
            to destination: VertexDescriptor? = nil,
            visiting stops: some Sequence<VertexDescriptor>
        ) -> StopRoute<VertexDescriptor, EdgeDescriptor, Int>? { disabledTrait() }

        public func shortestPath<Weight>(
            fromAnyOf sources: some Sequence<VertexDescriptor>,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        public func shortestPath<Weight>(
            from source: VertexDescriptor,
            until condition: @escaping (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        public func shortestPathSequence<Weight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> AlgorithmResults<GraphPath<VertexDescriptor, EdgeDescriptor>, Never> { disabledTrait() }

        public func allShortestPaths<Weight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] { disabledTrait() }

        public func allPaths(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            maxLength: Int? = nil
        ) -> EmptyCollection<GraphPath<VertexDescriptor, EdgeDescriptor>> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        public func kShortestPaths<Weight>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            k: Int,
            weight: CostDefinition<Self, Weight>
        ) -> [GraphPath<VertexDescriptor, EdgeDescriptor>] { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        public func shortestPaths<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> SingleSourceShortestPaths<VertexDescriptor, EdgeDescriptor, Weight.Distance> { disabledTrait() }

        public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, Weight> { disabledTrait() }
    }

    // The Analysis trait declares these with its own message when it is disabled too.
    #if GRAPHS_ANALYSIS
        @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
        extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
            public func eccentricities<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Eccentricities<VertexDescriptor, W.Distance> {
                disabledTrait()
            }
            public func eccentricity<W: NonnegativeWeight>(of source: VertexDescriptor, weight: CostDefinition<Self, W>) -> Cost<W.Distance>? {
                disabledTrait()
            }
            public func radius<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Cost<W.Distance>? { disabledTrait() }
            public func diameter<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Cost<W.Distance>? { disabledTrait() }
        }
    #endif
#endif

#if GRAPHS_USES_TRAITS && (!GRAPHS_PATHFINDING || !GRAPHS_GRID_GRAPH)
    @available(*, unavailable, message: "Grid heuristics require the \"GridGraph\" and \"Pathfinding\" traits of swift-graphs.")
    extension Heuristic where Graph.VertexDescriptor == GridGraph.Vertex {
        public static func manhattanDistance(to destination: GridGraph.Vertex) -> Self where EstimatedCost == UInt { disabledTrait() }
        public static func euclideanDistance(to destination: GridGraph.Vertex) -> Self where EstimatedCost == Double { disabledTrait() }
    }
#endif
