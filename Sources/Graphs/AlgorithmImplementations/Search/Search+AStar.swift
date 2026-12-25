#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
        /// Creates an A* search algorithm with custom cost calculation.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        ///   - calculateTotalCost: A function to combine g-score and h-score
        /// - Returns: An A* search algorithm
        @inlinable
        public static func aStar<Graph, EdgeWeight: NonnegativeWeight, HScore, FScore>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (EdgeWeight.Distance, HScore) -> FScore
        ) -> Self where Self == AStarSearch<Graph, EdgeWeight, HScore, FScore> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload, HScore) -> FScore
        ) -> Self where Self == AStarSearch<Graph, Nonnegative<Graph.Payload>, HScore, FScore>, Graph.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value), heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Creates an A* search algorithm with simple addition for cost calculation.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        /// - Returns: An A* search algorithm
        @inlinable
        public static func aStar<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, EdgeWeight.Distance>
        ) -> Self where Self == AStarSearch<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload>) -> Self
        where Self == AStarSearch<Graph, Nonnegative<Graph.Payload>, Graph.Payload, Graph.Payload>, Graph.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value), heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

    }

    /// An A* search algorithm implementation for the SearchAlgorithm protocol.
    ///
    /// This struct wraps the core A* algorithm to provide a SearchAlgorithm interface,
    /// making it easy to use A* as a general search algorithm.
    public struct AStarSearch<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight,
        HScore: AdditiveArithmetic,
        FScore: Comparable
    >: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance
        public typealias Event = AStar<Graph, EdgeWeight, HScore, FScore>.Event

        /// The cost used for both search and goal queries.
        public var weight: CostDefinition<Graph, EdgeWeight> { configuration.weight }

        @usableFromInline var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>
        /// Estimates the remaining cost from a vertex to the goal.
        public let heuristic: Heuristic<Graph, HScore>
        /// Combines the cost so far with the estimate into a priority.
        public let calculateTotalCost: (Weight, HScore) -> FScore

        /// Creates a strategy with a custom priority calculation.
        @inlinable
        public init(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight, HScore) -> FScore
        ) {
            self.configuration = .init(weight)
            self.heuristic = heuristic
            self.calculateTotalCost = calculateTotalCost
        }

        @inlinable
        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ObservedAlgorithm<AStar<Graph, EdgeWeight, HScore, FScore>> {
            var search = AStar(
                on: graph,
                from: source,
                edgeWeight: weight,
                heuristic: heuristic,
                calculateTotalCost: calculateTotalCost
            )
            search.configuration = configuration
            return .init(base: search, observation: observation)
        }
    }

    extension AStarSearch: AlgorithmObserving {}
#endif
