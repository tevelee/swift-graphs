#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension SearchAlgorithm {
        /// Skips weight reads for edges into settled vertices. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @inlinable
        public static func uniformCostSearch<Graph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == UniformCostSearch<Graph, EdgeWeight> {
            Dijkstra(weight: weight).skippingSettledDestinations()
        }
    }

    extension SearchAlgorithm where Self: ShortestDistancesAlgorithm {
        /// Reads stored weights only for unsettled destinations. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<Graph: EdgeValuedGraph>() -> Self
        where Self == UniformCostSearch<Graph, Graph.Payload>, Graph.Payload: NonnegativeWeight {
            Dijkstra(weight: .value).skippingSettledDestinations()
        }
    }

    extension Dijkstra where Graph.VertexDescriptor: Hashable {
        /// Returns a uniform-cost search with the same limits and rules.
        /// Edges into settled vertices are examined but skip policy checks, weight reads and relaxation events.
        @inlinable
        public func skippingSettledDestinations() -> UniformCostSearch<Graph, EdgeWeight> {
            var search = UniformCostSearch(weight: weight)
            search.configuration = configuration
            return search
        }
    }

    /// Uniform-cost search, which finds the same distances as ``Dijkstra`` but skips edges into settled vertices.
    ///
    /// A search returns ``UniformCostSearchVisits``, which advances as you read it.
    ///
    /// - Complexity: O((V + E) log V) where V is the number of vertices and E is the number of edges
    public struct UniformCostSearch<
        Graph: IncidenceGraph,
        EdgeWeight: NonnegativeWeight
    >: SearchAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The type in which weights add up to the distance of a route.
        public typealias Weight = EdgeWeight.Distance
        /// The accumulated cost reported by single-source and multi-source queries.
        public typealias Distance = Weight
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor
        /// Uniform-cost search and Dijkstra publish the same event types.
        public typealias Event = Dijkstra<Graph, EdgeWeight>.Event
        /// Event selectors shared with Dijkstra.
        public typealias EventCases = Dijkstra<Graph, EdgeWeight>.EventCases

        /// The cost definition for edge weights.
        public var weight: CostDefinition<Graph, EdgeWeight> { configuration.weight }
        @usableFromInline var configuration: WeightedSearchConfiguration<Graph, EdgeWeight>
        @inlinable var rows: SearchRows<Graph>? {
            get { configuration.rows }
            set { configuration.rows = newValue }
        }

        /// Creates a new uniform cost search algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, EdgeWeight>) {
            self.configuration = .init(weight)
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
        ) -> ObservedAlgorithm<UniformCostSearchVisits<Graph, EdgeWeight>> {
            var search = UniformCostSearchVisits(on: graph, from: source, weight: weight)
            search.configuration = configuration
            return .init(base: search, observation: observation)
        }
    }

    extension UniformCostSearch: AlgorithmObserving, ReplayingRowStrategy {}

    extension UniformCostSearchVisits: SettledSearch {
        /// The graph used to settle these vertices.
        public var searchedGraph: Graph { graph }
    }

    extension UniformCostSearch: ShortestPathUntilAlgorithm, ShortestDistanceAlgorithm {
        /// Returns the cost of the first matching settled vertex.
        @inlinable
        public func shortestDistance(
            from source: Graph.VertexDescriptor,
            until isGoal: (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> Weight? {
            guard let goal = configuration.firstGoal(from: source, until: isGoal, in: graph, skippingSettledDestinations: true, observation: observation) else {
                return nil
            }
            return configuration.cancellation.checkedRead(goal.currentDistance())
        }

        /// Reconstructs a path to the first matching settled vertex.
        @inlinable
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            until condition: @escaping (Graph.VertexDescriptor) -> Bool,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            guard let goal = configuration.firstGoal(from: source, until: condition, in: graph, skippingSettledDestinations: true, observation: observation)
            else { return nil }
            return goal.recordedPath(to: goal.currentVertex, in: graph)
        }
    }
    extension ShortestPathAlgorithm where Self: ShortestDistanceAlgorithm & ShortestDistancesAlgorithm {
        /// Skips weight reads for edges into settled vertices. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == UniformCostSearch<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    extension ShortestPathAlgorithm where Self: ShortestDistancesAlgorithm & SearchAlgorithm & ShortestDistanceAlgorithm {
        /// Reads stored weights only for unsettled destinations. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == UniformCostSearch<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm {
        /// Skips weight reads for edges into settled vertices. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == UniformCostSearch<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm & SearchAlgorithm {
        /// Reads stored weights only for unsettled destinations. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == UniformCostSearch<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    extension UniformCostSearch: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph {
        /// Saves only finalized visits, preserving the configured search limits.
        @inlinable
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
            search(from: source, in: graph, observation: observation).savedPaths(
                from: source,
                listing: rows?.vertices,
                distance: { $0 },
                exhausted: \.exhausted
            )
        }
    }

    extension UniformCostSearch: ShortestDistancesAlgorithm {
        /// Writes settled costs without retaining a separate predecessor tree.
        @inlinable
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
        @inlinable
        public func shortestDistances<M: MutablePropertyMap<Graph.VertexDescriptor, Weight?>>(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            storingIn distances: inout M,
            observation: AlgorithmObservation<Event>?
        ) -> Bool {
            var iterator = search(from: source, in: graph, observation: observation).makeIterator()
            while let visit = iterator.next() {
                let distance = visit.settledDistance
                guard !configuration.cancellation.hasRunOut else { return false }
                distances[visit.currentVertex] = distance
            }
            return !configuration.cancellation.hasRunOut && iterator.exhausted
        }
    }

    extension UniformCostSearch {
        /// Keeps the configured rules and limits. Equal-cost arrivals must still be examined
        /// after settlement, since zero-cost edges can add another optimal predecessor.
        @inlinable
        public func recordingAllPredecessors() -> BacktrackingDijkstra<Graph, EdgeWeight> {
            var search = Dijkstra<Graph, EdgeWeight>(weight: weight)
            search.configuration = configuration
            return search.recordingAllPredecessors()
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Skips weight reads for edges into settled vertices. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == UniformCostSearch<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Reads stored weights only for unsettled destinations. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & EdgeValuedGraph>() -> Self
        where Self == UniformCostSearch<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    extension SingleSourceShortestPathAlgorithm {
        /// Skips weight reads for edges into settled vertices. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & VertexListGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> Self
        where Self == UniformCostSearch<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Reads stored weights only for unsettled destinations. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == UniformCostSearch<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: NonnegativeWeight {
            .init(weight: .value)
        }
    }

    extension ShortestPathsForAllPairsAlgorithm {
        /// Use `shortestPaths(repeating: .uniformCostSearch(weight: .unit))`. With `using:`, append `.allPairs()`.
        /// For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & VertexListGraph, W: NonnegativeWeight>(
            weight: CostDefinition<G, W>
        ) -> UniformCostSearch<G, W>
        where Self == RepeatedSingleSource<UniformCostSearch<G, W>>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Use `shortestPaths(repeating: .uniformCostSearch())`. With `using:`, append `.allPairs()`.
        /// To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> UniformCostSearch<G, G.Payload>
        where
            Self == RepeatedSingleSource<UniformCostSearch<G, G.Payload>>,
            G.VertexDescriptor: Hashable,
            G.Payload: NonnegativeWeight
        {
            .init(weight: .value)
        }
    }

    extension AllShortestPathsAlgorithm {
        /// Append `.recordingAllPredecessors()` to keep equally cheap routes. For a `UInt` field in a stored record, pass `weight: .value(\.minutes)`.
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph, W: NonnegativeWeight>(weight: CostDefinition<G, W>) -> UniformCostSearch<G, W>
        where Self == BacktrackingDijkstra<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Append `.recordingAllPredecessors()` to keep equally cheap routes. To count hops, pass `weight: .unit`.
        ///
        /// Equivalent to passing `weight: .value`. The stored value must conform to ``NonnegativeWeight``.
        @_disfavoredOverload
        @inlinable
        public static func uniformCostSearch<G: IncidenceGraph & EdgeValuedGraph>() -> UniformCostSearch<G, G.Payload>
        where
            Self == BacktrackingDijkstra<G, G.Payload>,
            G.VertexDescriptor: Hashable,
            G.Payload: NonnegativeWeight
        {
            .init(weight: .value)
        }
    }

#endif
