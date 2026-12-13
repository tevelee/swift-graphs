#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    // Keep an overflowing priority behind every smaller representable score. The stored
    // distance is unchanged, and a later relaxation can still improve this vertex.
    @inlinable
    func aStarPriority<Weight: AdditiveArithmetic & Comparable>(_ distance: Weight, _ estimate: Weight) -> Weight {
        if estimate <= .zero { return distance + estimate }
        if case .finite(let score) = Cost.finite(distance).addingNonnegative(estimate) { return score }
        guard let integer = distance as? any FixedWidthInteger, let maximum = type(of: integer).max as? Weight else {
            preconditionFailure("Only fixed-width integer priorities can overflow")
        }
        return maximum
    }

    extension ShortestPathUntilAlgorithm {
        /// Creates an A* shortest path algorithm with custom cost calculation.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        ///   - calculateTotalCost: A function to combine g-score and h-score
        /// - Returns: An A* shortest path algorithm
        @inlinable
        public static func aStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight, HScore, FScore>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (EdgeWeight.Distance, HScore) -> FScore
        ) -> Self where Self == AStarShortestPathAlgorithm<Graph, EdgeWeight, HScore, FScore> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Creates an A* shortest path algorithm with simple addition for cost calculation.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        /// - Returns: An A* shortest path algorithm
        @inlinable
        public static func aStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, EdgeWeight.Distance>
        ) -> Self where Self == AStarShortestPathAlgorithm<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }
    }

    extension ShortestDistanceAlgorithm {
        /// Uses nonnegative costs and a consistent heuristic that is zero at every goal.
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, EdgeWeight.Distance>
        ) -> Self
        where Self == AStarShortestPathAlgorithm<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Orders the frontier with a caller-provided total score and returns the travel cost to the goal.
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph, EdgeWeight: NonnegativeWeight, HScore, FScore>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (EdgeWeight.Distance, HScore) -> FScore
        ) -> Self where Self == AStarShortestPathAlgorithm<Graph, EdgeWeight, HScore, FScore> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }
    }

    extension ShortestPathAlgorithm {
        /// Creates an A* shortest path algorithm with custom cost calculation.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        ///   - calculateTotalCost: A function to combine g-score and h-score
        /// - Returns: An A* shortest path algorithm
        @inlinable
        public static func aStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight, HScore, FScore>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (EdgeWeight.Distance, HScore) -> FScore
        ) -> Self where Self == AStarShortestPathAlgorithm<Graph, EdgeWeight, HScore, FScore> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Creates an A* shortest path algorithm with simple addition for cost calculation.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        /// - Returns: An A* shortest path algorithm
        @inlinable
        public static func aStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, EdgeWeight.Distance>
        ) -> Self where Self == AStarShortestPathAlgorithm<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }
    }

    /// An A* shortest path algorithm implementation.
    ///
    /// This struct wraps the core A* algorithm to provide both ``ShortestPathAlgorithm``
    /// and ``ShortestPathUntilAlgorithm`` interfaces, supporting point-to-point and condition-based search.
    ///
    /// - Complexity: O((V + E) log V) where V is the number of vertices and E is the number of edges
    public struct AStarShortestPathAlgorithm<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight,
        HScore: AdditiveArithmetic,
        FScore: Comparable
    >: ShortestPathUntilAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

        /// The event type emitted by the core algorithm.
        public typealias Event = AStar<Graph, EdgeWeight, HScore, FScore>.Event

        /// The cost definition for edge weights.
        public var weight: CostDefinition<Graph, EdgeWeight> { configuration.weight }
        @usableFromInline var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>
        /// The heuristic function for estimating remaining cost.
        public let heuristic: Heuristic<Graph, HScore>
        /// The function to combine g-score and h-score.
        public let calculateTotalCost: (Weight, HScore) -> FScore

        /// Creates a new A* shortest path algorithm.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        ///   - calculateTotalCost: A function to combine g-score and h-score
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

        /// Finds the shortest path from source until a condition is met using A*.
        ///
        /// - Parameters:
        ///   - source: The source vertex
        ///   - condition: The condition that determines when to stop
        ///   - graph: The graph to search in
        ///   - observation: An optional observation of the algorithm progress
        /// - Returns: The shortest path to the first vertex that satisfies the condition, if one exists
        @inlinable
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            guard let result = firstGoal(from: source, until: condition, in: graph, observation: observation) else { return nil }
            return result.shortestPath(to: result.currentVertex, in: graph)
        }

        @inlinable
        func firstGoal(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> AStar<Graph, EdgeWeight, HScore, FScore>.Result? {
            var search = AStar(on: graph, from: source, edgeWeight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
            search.configuration = configuration
            return IteratorSequence(search.makeIterator(observation: observation)).first { isGoal($0.currentVertex) }
        }
    }

    extension AStarShortestPathAlgorithm: ShortestPathWithDistanceAlgorithm {
        /// Reconstructs the path and reads the accumulated distance at the same goal visit.
        public func shortestPathWithDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> (path: Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>, distance: Weight)? {
            guard let result = firstGoal(from: source, until: isGoal, in: graph, observation: observation),
                let path = result.shortestPath(to: result.currentVertex, in: graph)
            else { return nil }
            return (path, result.currentDistance())
        }
    }

    extension AStarShortestPathAlgorithm: ShortestDistanceAlgorithm {
        /// Returns the travel cost at the first goal reached by the search.
        @inlinable
        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Weight? {
            firstGoal(from: source, until: isGoal, in: graph, observation: observation)?.currentDistance()
        }
    }

    extension AStarShortestPathAlgorithm: AlgorithmObserving {}

    // MARK: - Destination-specific A* with HeuristicToDestination

    extension ShortestPathAlgorithm {
        static func aStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight, HScore, FScore>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: HeuristicToDestination<Graph, HScore>,
            calculateTotalCost: @escaping (EdgeWeight.Distance, HScore) -> FScore
        ) -> Self where Self == AStarShortestPathToDestination<Graph, EdgeWeight, HScore, FScore> {
            .init(weight: weight, heuristicForDestination: heuristic, calculateTotalCost: calculateTotalCost)
        }

        static func aStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: HeuristicToDestination<Graph, EdgeWeight.Distance>
        ) -> Self where Self == AStarShortestPathToDestination<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .init(weight: weight, heuristicForDestination: heuristic, calculateTotalCost: aStarPriority)
        }
    }

    struct AStarShortestPathToDestination<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight,
        HScore: AdditiveArithmetic,
        FScore: Comparable
    >: ShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        typealias Weight = EdgeWeight.Distance
        typealias Event = AStar<Graph, EdgeWeight, HScore, FScore>.Event

        let weight: CostDefinition<Graph, EdgeWeight>
        let heuristicForDestination: HeuristicToDestination<Graph, HScore>
        let calculateTotalCost: (Weight, HScore) -> FScore

        func shortestPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            graph.shortestPath(
                from: source,
                to: destination,
                using: .aStar(
                    weight: weight,
                    heuristic: heuristicForDestination.estimatedCost(destination),
                    calculateTotalCost: calculateTotalCost
                ),
                observation: observation
            )
        }
    }

    struct HeuristicToDestination<Graph: Graphs.Graph, EstimatedCost> {
        let estimatedCost: (Graph.VertexDescriptor) -> Heuristic<Graph, EstimatedCost>
    }

    #if canImport(simd)
        import simd

        extension HeuristicToDestination where Graph: PropertyGraph {
            static func euclideanDistance<Coordinate: SIMD>(
                of coordinates: @escaping (Graph.VertexProperties) -> Coordinate
            ) -> Self where EstimatedCost == Coordinate.Scalar, Coordinate.Scalar: FloatingPoint {
                .init { destination in
                    .euclideanDistance(to: destination, of: coordinates)
                }
            }

            static func manhattanDistance<Coordinate: SIMD>(
                of coordinates: @escaping (Graph.VertexProperties) -> Coordinate
            ) -> Self where EstimatedCost == Coordinate.Scalar, Coordinate.Scalar: FloatingPoint {
                .init { destination in
                    .manhattanDistance(to: destination, of: coordinates)
                }
            }
        }
    #endif

    extension AStarShortestPathToDestination: AlgorithmObserving {}
#endif
