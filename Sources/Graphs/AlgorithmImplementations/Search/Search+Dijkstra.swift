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

    /// A Dijkstra search algorithm implementation for the SearchAlgorithm protocol.
    ///
    /// This struct wraps the core Dijkstra algorithm to provide a SearchAlgorithm interface,
    /// making it easy to use Dijkstra as a general search algorithm for finding shortest paths.
    ///
    /// - Complexity: O((V + E) log V) where V is the number of vertices and E is the number of edges
    public struct DijkstraSearch<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >: SearchAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance
        public typealias Event = Dijkstra<Graph, EdgeWeight>.Event

        /// The cost definition for edge weights.
        public var edgeWeight: CostDefinition<Graph, EdgeWeight> { configuration.weight }
        @usableFromInline var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>

        /// Creates a new Dijkstra search algorithm.
        ///
        /// - Parameter edgeWeight: The cost definition for edge weights.
        @inlinable
        public init(edgeWeight: CostDefinition<Graph, EdgeWeight>) {
            self.configuration = .init(edgeWeight)
        }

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

    extension DijkstraSearch: AlgorithmObserving {}
#endif
