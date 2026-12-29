#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    // A* conforms to all three protocols. Order the factories by specificity so
    // mixed queries select one without penalizing every path and distance call.
    // ShortestPathUntilAlgorithm refines ShortestPathAlgorithm, keeping the
    // explicit weight first for an unqualified reference such as Strategy.aStar.
    extension SearchAlgorithm where Self: ShortestPathUntilAlgorithm & ShortestDistanceAlgorithm {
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
        ) -> Self where Self == AStar<Graph, EdgeWeight, HScore, FScore> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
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
        ) -> Self where Self == AStar<Graph, EdgeWeight, EdgeWeight.Distance, EdgeWeight.Distance> {
            .init(weight: weight, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }
    }

    extension SearchAlgorithm where Self: ShortestPathAlgorithm & ShortestDistanceAlgorithm {
        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @inlinable
        public static func aStar<Graph: EdgeValuedGraph, HScore, FScore>(
            heuristic: Heuristic<Graph, HScore>,
            calculateTotalCost: @escaping (Graph.Payload.Distance, HScore) -> FScore
        ) -> Self where Self == AStar<Graph, Graph.Payload, HScore, FScore>, Graph.Payload: NonnegativeWeight {
            .init(weight: .value, heuristic: heuristic, calculateTotalCost: calculateTotalCost)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @inlinable
        public static func aStar<Graph: EdgeValuedGraph>(heuristic: Heuristic<Graph, Graph.Payload.Distance>) -> Self
        where Self == AStar<Graph, Graph.Payload, Graph.Payload.Distance, Graph.Payload.Distance>, Graph.Payload: NonnegativeWeight {
            .init(weight: .value, heuristic: heuristic, calculateTotalCost: aStarPriority)
        }
    }

    /// The A* algorithm, which uses an estimate of the remaining cost to examine fewer vertices than ``Dijkstra``.
    ///
    /// A search returns ``AStarVisits``, which advances as you read it.
    public struct AStar<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight,
        HScore: AdditiveArithmetic,
        FScore: Comparable
    >: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// Details about an edge that improved its destination's distance.
        public typealias Relaxation = EdgeRelaxation<Edge, Weight>

        /// An event emitted while A* runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event: HasEventCases {
            /// The named selectors for this event stream.
            public typealias Cases = EventCases

            /// A vertex was removed from the priority queue for examination.
            case vertexExamined(Vertex)
            /// An outgoing edge was examined.
            case edgeExamined(Edge)
            /// An edge improved its destination's score.
            case edgeRelaxed(Relaxation)
            /// An edge did not improve its destination's score.
            case edgeNotRelaxed(Edge)
            /// A vertex and all of its outgoing edges were finished.
            case vertexFinished(Vertex)
        }

        /// Selectors for A* events.
        public enum EventCases {
            /// Selects examined vertices.
            public static var vertexExamined: AlgorithmEventCase<Event, Vertex> {
                .vertexExamined
            }
            /// Selects examined edges.
            public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
                .edgeExamined
            }
            /// Selects successful edge relaxations.
            public static var edgeRelaxed: AlgorithmEventCase<Event, Relaxation> {
                .edgeRelaxed
            }
            /// Selects edges that were not relaxed.
            public static var edgeNotRelaxed: AlgorithmEventCase<Event, Edge> {
                .edgeNotRelaxed
            }
            /// Selects finished vertices.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> { .vertexFinished }
        }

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
        ) -> ObservedAlgorithm<AStarVisits<Graph, EdgeWeight, HScore, FScore>> {
            var search = AStarVisits(
                on: graph,
                from: source,
                weight: weight,
                heuristic: heuristic,
                calculateTotalCost: calculateTotalCost
            )
            search.configuration = configuration
            return .init(base: search, observation: observation)
        }
    }

    extension AStar.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, EdgeWeight.Distance: Sendable {}

    extension AStar: AlgorithmObserving, ReplayingSearch {
        var rows: SearchRows<Graph>? {
            get { configuration.rows }
            set { configuration.rows = newValue }
        }
    }

    extension AStar.Event: VertexExaminedEvent, VertexFinishedEvent, EdgeExaminedEvent, EdgeRelaxedEvent, EdgeNotRelaxedEvent {
        /// Returns a finished vertex carried by the event.
        @inlinable
        public static func finishedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexFinished(let vertex) = event else { return nil }
            return vertex
        }

        /// Returns the examined vertex carried by the event.
        @inlinable
        public static func examinedVertex(from event: Self) -> Graph.VertexDescriptor? {
            guard case .vertexExamined(let vertex) = event else { return nil }
            return vertex
        }

        /// Returns the examined edge carried by the event.
        @inlinable
        public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeExamined(let edge) = event else { return nil }
            return edge
        }

        /// Returns the edge that did not improve the distance.
        @inlinable
        public static func unrelaxedEdge(from event: Self) -> Graph.EdgeDescriptor? {
            guard case .edgeNotRelaxed(let edge) = event else { return nil }
            return edge
        }

        /// Returns successful edge-relaxation details carried by the event.
        @inlinable
        public static func relaxation(from event: Self) -> AStar.Relaxation? {
            guard case .edgeRelaxed(let relaxation) = event else { return nil }
            return relaxation
        }
    }
#endif
