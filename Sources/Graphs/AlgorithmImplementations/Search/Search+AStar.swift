#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
        /// Creates an A* search algorithm with custom cost calculation.
        ///
        /// - Parameters:
        ///   - edgeWeight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        ///   - calculateTotalCost: A function to combine g-score and h-score
        /// - Returns: An A* search algorithm
        @inlinable
        public static func aStar<Graph, EdgeWeight: NonnegativeWeight, HScore, FScore>(
            weight edgeWeight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (EdgeWeight.Distance, HScore) -> FScore
        ) -> Self where Self == AStarSearch<Graph, EdgeWeight, HScore, FScore> {
            .init(edgeWeight: edgeWeight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Compatibility spelling for the `aStar(weight:heuristic:calculateTotalCost:)` factory.
        @inlinable
        public static func aStar<Graph, EdgeWeight: NonnegativeWeight, HScore, FScore>(
            edgeWeight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (EdgeWeight.Distance, HScore) -> FScore
        ) -> Self where Self == AStarSearch<Graph, EdgeWeight, HScore, FScore> {
            .aStar(weight: edgeWeight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Creates an A* search algorithm with simple addition for cost calculation.
        ///
        /// - Parameters:
        ///   - edgeWeight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        /// - Returns: An A* search algorithm
        @inlinable
        public static func aStar<Graph, EdgeWeight: NonnegativeWeight>(
            weight edgeWeight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, EdgeWeight.Distance>
        ) -> Self where Self == AStarSearch<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .init(edgeWeight: edgeWeight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Compatibility spelling for the `aStar(weight:heuristic:)` factory.
        @inlinable
        public static func aStar<Graph, EdgeWeight: NonnegativeWeight>(
            edgeWeight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, EdgeWeight.Distance>
        ) -> Self where Self == AStarSearch<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .aStar(weight: edgeWeight, heuristic: heuristic)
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

        /// Creates a strategy with a custom priority calculation.
        @inlinable
        public init(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight, HScore) -> FScore
        ) {
            self.init(edgeWeight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        public var edgeWeight: CostDefinition<Graph, EdgeWeight> { configuration.weight }
        @usableFromInline var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>
        public let heuristic: Heuristic<Graph, HScore>
        public let calculateTotalCost: (Weight, HScore) -> FScore

        @_disfavoredOverload
        @inlinable
        public init(
            edgeWeight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Weight, HScore) -> FScore
        ) {
            self.configuration = .init(edgeWeight)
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
                edgeWeight: edgeWeight,
                heuristic: heuristic,
                calculateTotalCost: calculateTotalCost
            )
            search.configuration = configuration
            return search.observing { event in observation?.receive(event) }
        }
    }

    extension AStarSearch: AlgorithmObserving {}
#endif
