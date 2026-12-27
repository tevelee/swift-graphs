#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
        /// Creates a Dijkstra search algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Dijkstra search algorithm instance.
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == Dijkstra<Graph, EdgeWeight> {
            .init(weight: weight)
        }
    }

    extension SearchAlgorithm where Self: ShortestDistancesAlgorithm {
        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == Dijkstra<Graph, Graph.Payload>, Graph.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    /// Dijkstra's algorithm, which finds the cheapest routes from a source when no edge has a negative weight.
    /// For fixed-width integer distances, routes whose cost exceeds the maximum value are skipped.
    ///
    /// The same strategy answers goal queries and fills distance maps. A search returns ``DijkstraVisits``,
    /// which advances as you read it.
    ///
    /// Distance queries use the supplied vertex map to record each improvement. Graphs with
    /// hashable vertices also support path reconstruction and condition-based search.
    ///
    /// - Complexity: O((V + E) log V) where V is the number of vertices and E is the number of edges
    public struct Dijkstra<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    > {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// Details about an edge that improved its destination's distance.
        public typealias Relaxation = EdgeRelaxation<Edge, Weight>

        /// An event emitted while Dijkstra's algorithm runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event {
            /// A vertex was removed from the priority queue for examination.
            case vertexExamined(Vertex)
            /// An outgoing edge was examined.
            case edgeExamined(Edge)
            /// An edge improved its destination's distance.
            case edgeRelaxed(Relaxation)
            /// An edge did not improve its destination's distance.
            case edgeNotRelaxed(Edge)
            /// A vertex and all of its outgoing edges were finished.
            case vertexFinished(Vertex)
        }

        /// Selectors for Dijkstra events.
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
                .init {
                    guard case .edgeNotRelaxed(let edge) = $0 else { return nil }
                    return edge
                }
            }
            /// Selects finished vertices.
            public static var vertexFinished: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .vertexFinished(let vertex) = $0 else { return nil }
                    return vertex
                }
            }
        }

        /// The cost definition for edge weights.
        public var weight: CostDefinition<Graph, EdgeWeight> { configuration.weight }
        @usableFromInline var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>
        @inlinable var rows: SearchRows<Graph>? {
            get { configuration.rows }
            set { configuration.rows = newValue }
        }

        /// Creates a new Dijkstra shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, EdgeWeight>) {
            self.configuration = .init(weight)
        }
    }

    extension Dijkstra.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable, EdgeWeight.Distance: Sendable {}

    extension Dijkstra: ReplayingRowStrategy, RowListingStrategy, StreamingRowStrategy where Graph.VertexDescriptor: Hashable {}

    extension Dijkstra: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
        /// Performs a Dijkstra search from the source vertex.
        ///
        /// - Parameters:
        ///   - source: The vertex to start search from.
        ///   - graph: The graph to search in.
        ///   - observation: An optional observation of the search progress.
        /// - Returns: A Dijkstra algorithm instance.
        @inlinable
        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ObservedAlgorithm<DijkstraVisits<Graph, EdgeWeight>> {
            var search = DijkstraVisits(on: graph, from: source, weight: weight)
            search.configuration = configuration
            return .init(base: search, observation: observation)
        }
    }

#endif
