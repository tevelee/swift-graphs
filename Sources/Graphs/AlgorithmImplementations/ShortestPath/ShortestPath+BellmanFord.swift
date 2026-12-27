#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm where Self: SingleSourceShortestPathAlgorithm {
        /// Creates a Bellman-Ford shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Bellman-Ford shortest path algorithm instance.
        @inlinable
        public static func bellmanFord<Graph: IncidenceGraph & EdgeListGraph & VertexListGraph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == BellmanFord<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func bellmanFord<Graph: IncidenceGraph & EdgeListGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == BellmanFord<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: AdditiveArithmetic {
            .init(weight: .value)
        }
    }

    extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm {
        /// Selects the closest matching vertex from the completed distance labels.
        @_disfavoredOverload
        @inlinable
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> Self where Self == BellmanFord<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph & EdgeValuedGraph>() -> Self
        where Self == BellmanFord<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Copies the final finite labels into a distance map.
        @_disfavoredOverload
        @inlinable
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> Self where Self == BellmanFord<G, W>, G.VertexDescriptor: Hashable { .init(weight: weight) }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph & EdgeValuedGraph>() -> Self
        where Self == BellmanFord<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestPathsForAllPairsAlgorithm {
        /// Configures repeated single-source searches with `allPairs()`.
        @inlinable
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> BellmanFord<G, W> where Self == RepeatedSingleSource<BellmanFord<G, W>>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph & EdgeValuedGraph>() -> BellmanFord<G, G.Payload>
        where Self == RepeatedSingleSource<BellmanFord<G, G.Payload>>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension BellmanFord: ShortestDistanceAlgorithm, ShortestDistancesAlgorithm, ShortestPathUntilAlgorithm {
        /// The cost accumulated along a route.
        public typealias Distance = Weight
    }

    extension SingleSourceShortestPathAlgorithm {
        /// Creates a Bellman-Ford single-source shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Bellman-Ford shortest path algorithm instance.
        @inlinable
        public static func bellmanFord<Graph: IncidenceGraph & EdgeListGraph & VertexListGraph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == BellmanFord<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func bellmanFord<Graph: IncidenceGraph & EdgeListGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == BellmanFord<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: AdditiveArithmetic {
            .init(weight: .value)
        }
    }

    /// The Bellman-Ford algorithm for finding shortest paths in graphs with negative edge weights.
    ///
    /// Bellman-Ford can handle graphs with negative edge weights and detects negative cycles.
    /// A cycle that only seems negative because of rounding does not count as one.
    /// Each search evaluates an edge’s cost once and sends events for every examination.
    /// On undirected graphs, each orientation has its own cost. Repeating a vertex
    /// in the listing does not repeat its incidences.
    /// It has a time complexity of O(VE) where V is the number of vertices and E is the number of edges.
    public struct BellmanFord<
        Graph: IncidenceGraph & EdgeListGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >: ShortestPathAlgorithm, SingleSourceShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, Weight>
        @usableFromInline var listing: BellmanFordRun<Graph, Weight>.Listing?

        /// Creates a new Bellman-Ford shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, Weight>) {
            self.weight = weight
        }

        // Keep this witness concrete so the client can specialize the relaxation loop.
        /// Reconstructs one route after checking for reachable negative cycles.
        @inlinable
        public func shortestPath(
            from source: Graph.VertexDescriptor,
            to destination: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
            shortestPaths(from: source, in: graph, observation: observation)
                .path(to: destination, in: graph)
        }

        /// Computes shortest paths from a single source to all reachable vertices using Bellman-Ford.
        ///
        /// - Parameters:
        ///   - source: The source vertex
        ///   - graph: The graph to search in
        ///   - observation: An optional observation to observe the algorithm progress
        /// - Returns: The result containing distances, predecessors, and negative cycle information
        @inlinable
        public func shortestPaths(
            from source: Graph.VertexDescriptor,
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
            let bellmanFord = BellmanFordRun(on: graph, edgeWeight: weight)
            let result = bellmanFord.shortestPathsFromSource(source, listing: listing, observation: observation)
            // Signed-cost relaxations are tentative until the whole search finishes.
            guard !graph.hasRunOut else {
                return .init(source: source, distances: [:], predecessors: [:], hasNegativeCycle: false, isComplete: false)
            }
            return SingleSourceShortestPaths(
                source: source,
                distances: result.distances,
                predecessors: result.predecessors,
                hasNegativeCycle: result.hasNegativeCycle
            )
        }
    }

    extension BellmanFord: AlgorithmObserving {}

    extension BellmanFord: RowListingStrategy {
        func sharingListing(_ vertices: [Graph.VertexDescriptor]) -> Self {
            var copy = self
            copy.listing = .init(vertices)
            return copy
        }
    }
#endif
