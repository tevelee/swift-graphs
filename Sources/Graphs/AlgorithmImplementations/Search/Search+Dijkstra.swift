#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
        /// Creates a Dijkstra search algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Dijkstra search algorithm instance.
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == DijkstraSearch<Graph, EdgeWeight> {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .nonnegative(.value)`.
        @_disfavoredOverload
        @inlinable
        public static func dijkstra<Graph: EdgeValuedGraph>() -> Self
        where Self == DijkstraSearch<Graph, Nonnegative<Graph.Payload>>, Graph.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .nonnegative(.value))
        }

    }

    /// A reusable Dijkstra strategy for lazy search, goal queries, distance maps and saved paths.
    ///
    /// Distance queries use the supplied vertex map to record each improvement. Graphs with
    /// hashable vertices also support path reconstruction and condition-based search.
    ///
    /// - Complexity: O((V + E) log V) where V is the number of vertices and E is the number of edges
    public struct DijkstraSearch<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    > {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance

        /// An event emitted while Dijkstra's algorithm runs.
        #if hasAttribute(nonexhaustive)
            @nonexhaustive
        #endif
        public enum Event {
            /// A vertex was removed from the priority queue for examination.
            case vertexExamined(Graph.VertexDescriptor)
            /// An outgoing edge was examined.
            case edgeExamined(Graph.EdgeDescriptor)
            /// An edge improved its destination's distance.
            case edgeRelaxed(EdgeRelaxation<Graph.EdgeDescriptor, Weight>)
            /// An edge did not improve its destination's distance.
            case edgeNotRelaxed(Graph.EdgeDescriptor)
            /// A vertex and all of its outgoing edges were finished.
            case vertexFinished(Graph.VertexDescriptor)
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

    extension DijkstraSearch: ReplayingRowStrategy, RowListingStrategy, StreamingRowStrategy where Graph.VertexDescriptor: Hashable {}

    extension DijkstraSearch: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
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
        ) -> ObservedAlgorithm<Dijkstra<Graph, EdgeWeight>> {
            var search = Dijkstra(on: graph, from: source, edgeWeight: weight)
            search.configuration = configuration
            return .init(base: search, observation: observation)
        }
    }

#endif
