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
            return .init(base: search, observation: observation)
        }
    }

    extension UniformCostSearchAlgorithm: AlgorithmObserving {}

    extension UniformCostSearch: SettledSearch {
        /// The graph used to settle these vertices.
        public var searchedGraph: Graph { graph }
    }

    extension UniformCostSearchAlgorithm: ShortestPathUntilAlgorithm, ShortestDistanceAlgorithm {
        /// Returns the cost of the first matching settled vertex.
        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Weight? {
            search(from: source, in: graph, observation: observation).first { isGoal($0.currentVertex) }?.currentDistance()
        }

        /// Reconstructs a path to the first matching settled vertex.
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            guard let goal = search(from: source, in: graph, observation: observation).first(where: { condition($0.currentVertex) }) else { return nil }
            return goal.shortestPath(to: goal.currentVertex, in: graph)
        }
    }
    extension ShortestPathAlgorithm {
        /// Uses uniform-cost search, skipping costs of edges into settled vertices.
        @_disfavoredOverload
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == UniformCostSearchAlgorithm<G, W>, G.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }
    }
    extension ShortestPathUntilAlgorithm {
        /// Uses uniform-cost search, skipping costs of edges into settled vertices.
        @_disfavoredOverload
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == UniformCostSearchAlgorithm<G, W>, G.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }
    }
    extension ShortestDistanceAlgorithm {
        /// Uses uniform-cost search, skipping costs of edges into settled vertices.
        @_disfavoredOverload
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == UniformCostSearchAlgorithm<G, W>, G.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }
    }

    extension UniformCostSearchAlgorithm: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph {
        /// Saves only finalized visits, preserving the configured search limits.
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
            search(from: source, in: graph, observation: observation).savedPaths(from: source, distance: { $0 }, exhausted: \.exhausted)
        }
    }

    extension UniformCostSearchAlgorithm: ShortestDistancesAlgorithm {
        /// Writes settled costs without retaining a separate predecessor tree.
        public func shortestDistances<M: MutablePropertyMap<Graph.VertexDescriptor, Weight?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn emptyMap: M,
            observation: AlgorithmObservation<Event>?
        ) -> M {
            var result = emptyMap
            shortestDistances(from: source, in: graph, storingIn: &result, observation: observation)
            return result
        }

        @discardableResult
        public func shortestDistances<M: MutablePropertyMap<Graph.VertexDescriptor, Weight?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout M,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            var iterator = search(from: source, in: graph, observation: observation).makeIterator()
            while let visit = iterator.next() {
                distances[visit.currentVertex] = visit.settledDistance
            }
            return !graph.hasRunOut && iterator.exhausted
        }
    }

    extension UniformCostSearchAlgorithm {
        /// Keeps the configured rules and limits. Equal-cost arrivals must still be examined
        /// after settlement, since zero-cost edges can add another optimal predecessor.
        public func recordingAllPredecessors() -> BacktrackingDijkstraAllShortestPathsAlgorithm<Graph, EdgeWeight> {
            var search = DijkstraSearch<Graph, EdgeWeight>(weight: edgeWeight)
            search.configuration = configuration
            return search.recordingAllPredecessors()
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Configures uniform-cost search with the given edge costs.
        @_disfavoredOverload
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == UniformCostSearchAlgorithm<G, W>, G.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }
    }

    extension SingleSourceShortestPathAlgorithm {
        /// Configures uniform-cost search with the given edge costs.
        @_disfavoredOverload
        public static func uniformCostSearch<G: IncidenceGraph & VertexListGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == UniformCostSearchAlgorithm<G, W>, G.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }
    }

    extension ShortestPathsForAllPairsAlgorithm {
        /// Configures uniform-cost search with the given edge costs.
        public static func uniformCostSearch<G: IncidenceGraph & VertexListGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>
        ) -> UniformCostSearchAlgorithm<G, W>
        where Self == RepeatedSingleSource<UniformCostSearchAlgorithm<G, W>>, G.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }
    }

    extension AllShortestPathsAlgorithm {
        /// Configures uniform-cost search with the given edge costs.
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> UniformCostSearchAlgorithm<G, W>
        where Self == BacktrackingDijkstraAllShortestPathsAlgorithm<G, W>, G.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }
    }

    extension AllShortestPathsUntilAlgorithm {
        /// Configures uniform-cost search with the given edge costs.
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> UniformCostSearchAlgorithm<G, W>
        where Self == BacktrackingDijkstraAllShortestPathsAlgorithm<G, W>, G.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }
    }
#endif
