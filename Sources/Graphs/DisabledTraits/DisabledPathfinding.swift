#if GRAPHS_USES_TRAITS && !GRAPHS_PATHFINDING
    // MARK: - Shortest paths

    extension DisabledAlgorithm: ShortestPathAlgorithm, ShortestPathUntilAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Equatable {
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? { disabledTrait() }
    }

    extension DisabledAlgorithm: SingleSourceShortestPathAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value> { disabledTrait() }
    }

    extension DisabledAlgorithm: KShortestPathsAlgorithm where Graph: IncidenceGraph, Value: AdditiveArithmetic & Comparable {
        public func kShortestPaths(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            k: Int,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] { disabledTrait() }
    }

    extension DisabledAlgorithm: ShortestPathsForAllPairsAlgorithm
    where Graph: IncidenceGraph & VertexListGraph, Graph.VertexDescriptor: Hashable, Value: AdditiveArithmetic & Comparable {
        public func shortestPathsForAllPairs(
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> AllPairsShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Value> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathAlgorithm {
        public static func dijkstra<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func aStar<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func bellmanFord<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func bidirectionalDijkstra<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func contractionHierarchy<Graph, Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func floydWarshall<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func johnson<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func yen<Graph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension SingleSourceShortestPathAlgorithm {
        public static func bellmanFord<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func spfa<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension KShortestPathsAlgorithm {
        public static func yen<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension ShortestPathsForAllPairsAlgorithm {
        public static func floydWarshall<Graph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func johnson<Graph, Weight>(
            edgeWeight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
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

    // MARK: - Searches

    extension DisabledAlgorithm: SearchAlgorithm where Graph: IncidenceGraph, Graph.VertexDescriptor: Hashable {
        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Never>?
        ) -> EmptyCollection<Graph.VertexDescriptor> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension SearchAlgorithm {
        public static func dijkstra<Graph, Weight>(
            edgeWeight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func aStar<Graph, Weight>(
            edgeWeight: CostDefinition<Graph, Weight>,
            heuristic: Heuristic<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
        public static func uniformCostSearch<Graph, Weight>(
            edgeWeight: CostDefinition<Graph, Weight>
        ) -> Self where Self == DisabledAlgorithm<Graph, Weight> { disabledTrait() }
    }

    // MARK: - Graphs

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable {
        public func shortestPath<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> Path<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        public func shortestPath<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            until condition: @escaping (VertexDescriptor) -> Bool,
            weight: CostDefinition<Self, Weight>
        ) -> Path<VertexDescriptor, EdgeDescriptor>? { disabledTrait() }

        public func allShortestPaths<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> [Path<VertexDescriptor, EdgeDescriptor>] { disabledTrait() }

        public func allPaths(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            maxLength: Int? = nil
        ) -> EmptyCollection<Path<VertexDescriptor, EdgeDescriptor>> { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        public func kShortestPaths<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            k: Int,
            weight: CostDefinition<Self, Weight>
        ) -> [Path<VertexDescriptor, EdgeDescriptor>] { disabledTrait() }
    }

    @available(*, unavailable, message: "Enable the \"Pathfinding\" trait of swift-graphs in Package.swift.")
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, Weight> { disabledTrait() }
    }
#endif
