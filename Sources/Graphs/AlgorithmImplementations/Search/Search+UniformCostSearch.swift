#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
        /// Creates a uniform cost search algorithm.
        ///
        /// - Parameter edgeWeight: The cost definition for edge weights.
        /// - Returns: A uniform cost search algorithm instance.
        @inlinable
        public static func uniformCostSearch<Graph, EdgeWeight: NonnegativeWeight>(
            weight edgeWeight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == UniformCostSearchAlgorithm<Graph, EdgeWeight> {
            DijkstraSearch(weight: edgeWeight).skippingSettledDestinations()
        }

        /// Compatibility spelling for the `uniformCostSearch(weight:)` factory.
        @inlinable
        public static func uniformCostSearch<Graph, EdgeWeight: NonnegativeWeight>(
            edgeWeight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == UniformCostSearchAlgorithm<Graph, EdgeWeight> {
            .uniformCostSearch(weight: edgeWeight)
        }
    }

    extension DijkstraSearch where Graph.VertexDescriptor: Hashable {
        /// Returns a uniform-cost search with the same limits and rules.
        /// Edges into settled vertices are examined but skip policy checks, weight reads and relaxation events.
        @inlinable
        public func skippingSettledDestinations() -> UniformCostSearchAlgorithm<Graph, EdgeWeight> {
            var search = UniformCostSearchAlgorithm(edgeWeight: edgeWeight)
            search.configuration = configuration
            return search
        }
    }

    /// A uniform cost search algorithm implementation for the SearchAlgorithm protocol.
    ///
    /// This struct wraps the core uniform cost search algorithm to provide a
    /// SearchAlgorithm interface, making it easy to use UCS as a general search algorithm.
    ///
    /// - Complexity: O((V + E) log V) where V is the number of vertices and E is the number of edges
    public struct UniformCostSearchAlgorithm<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >: SearchAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance
        public typealias Event = UniformCostSearch<Graph, EdgeWeight>.Event

        /// The cost definition for edge weights.
        public var edgeWeight: CostDefinition<Graph, EdgeWeight> { configuration.weight }
        @usableFromInline var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>

        /// Creates a new uniform cost search algorithm.
        ///
        /// - Parameter edgeWeight: The cost definition for edge weights.
        @inlinable
        public init(edgeWeight: CostDefinition<Graph, EdgeWeight>) {
            self.configuration = .init(edgeWeight)
        }

        /// Performs a uniform cost search from the source vertex.
        ///
        /// - Parameters:
        ///   - source: The vertex to start search from.
        ///   - graph: The graph to search in.
        ///   - observation: An optional observation of the search progress.
        /// - Returns: A uniform cost search algorithm instance.
        @inlinable
        public func search(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ObservedAlgorithm<UniformCostSearch<Graph, EdgeWeight>> {
            var search = UniformCostSearch(on: graph, from: source, edgeWeight: edgeWeight)
            search.configuration = configuration
            return search.observing { event in observation?.receive(event) }
        }
    }

    extension UniformCostSearchAlgorithm: AlgorithmObserving {}
#endif
