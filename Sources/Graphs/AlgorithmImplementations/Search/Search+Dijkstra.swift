#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
        /// Creates a Dijkstra search algorithm.
        ///
        /// - Parameter edgeWeight: The cost definition for edge weights.
        /// - Returns: A Dijkstra search algorithm instance.
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(
            weight edgeWeight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == DijkstraSearch<Graph, EdgeWeight> {
            .init(edgeWeight: edgeWeight)
        }

        /// Compatibility spelling for the `dijkstra(weight:)` factory.
        @inlinable
        public static func dijkstra<Graph, EdgeWeight: NonnegativeWeight>(
            edgeWeight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == DijkstraSearch<Graph, EdgeWeight> {
            .dijkstra(weight: edgeWeight)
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

        /// Creates a new Dijkstra shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, EdgeWeight>) {
            self.configuration = .init(weight)
        }
        /// The cost used to explore an edge.
        public var edgeWeight: CostDefinition<Graph, EdgeWeight> { weight }

        /// Creates a search using the supplied edge costs.
        @_disfavoredOverload
        @inlinable
        public init(edgeWeight: CostDefinition<Graph, EdgeWeight>) {
            self.init(weight: edgeWeight)
        }
    }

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
            var search = Dijkstra(on: graph, from: source, edgeWeight: edgeWeight)
            search.configuration = configuration
            return search.observing { event in observation?.receive(event) }
        }
    }

#endif
