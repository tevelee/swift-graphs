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

    extension ShortestDistanceAlgorithm {
        /// Uses nonnegative costs and a consistent heuristic that is zero at every goal.
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, EdgeWeight.Distance>
        ) -> Self
        where Self == AStarSearch<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload>) -> Self
        where Self == AStarSearch<Graph, Nonnegative<Graph.Payload>, Graph.Payload, Graph.Payload>, Graph.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value), heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Orders the frontier with a caller-provided total score and returns the travel cost to the goal.
        @_disfavoredOverload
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
    }

    extension ShortestPathAlgorithm where Self: ShortestDistanceAlgorithm {
        /// Creates an A* shortest path algorithm with custom cost calculation.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        ///   - calculateTotalCost: A function to combine g-score and h-score
        /// - Returns: An A* shortest path algorithm
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight, HScore, FScore>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (EdgeWeight.Distance, HScore) -> FScore
        ) -> Self where Self == AStarSearch<Graph, EdgeWeight, HScore, FScore> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph: IncidenceGraph & EdgeValuedGraph, HScore, FScore>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload, HScore) -> FScore
        ) -> Self where Self == AStarSearch<Graph, Nonnegative<Graph.Payload>, HScore, FScore>, Graph.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value), heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Creates an A* shortest path algorithm with simple addition for cost calculation.
        ///
        /// - Parameters:
        ///   - weight: The cost definition for edge weights
        ///   - heuristic: The heuristic function for estimating remaining cost
        /// - Returns: An A* shortest path algorithm
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>,
            heuristic: Heuristic<Graph, EdgeWeight.Distance>
        ) -> Self where Self == AStarSearch<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func aStar<Graph: IncidenceGraph & EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload>) -> Self
        where Self == AStarSearch<Graph, Nonnegative<Graph.Payload>, Graph.Payload, Graph.Payload>, Graph.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value), heuristic: heuristic, calculateTotalCost: aStarPriority)
        }
    }

    extension AStarSearch: ShortestPathUntilAlgorithm {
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
            var iterator = search(from: source, in: graph, observation: observation).makeIterator()
            return iterator.advance(expandingGoal: observation != nil, until: isGoal)
        }
    }

    extension AStarSearch: ShortestDistanceAlgorithm {
        /// Returns the travel cost at the first goal reached by the search.
        @inlinable
        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Weight? {
            guard let goal = firstGoal(from: source, until: isGoal, in: graph, observation: observation) else { return nil }
            return configuration.cancellation.checkedRead(goal.currentDistance())
        }
    }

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
