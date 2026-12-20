#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm where Self: SingleSourceShortestPathAlgorithm {
        /// Creates a Bellman-Ford shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Bellman-Ford shortest path algorithm instance.
        @inlinable
        public static func bellmanFord<Graph: IncidenceGraph & EdgeListGraph & VertexListGraph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == BellmanFordShortestPath<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func bellmanFord<Graph: IncidenceGraph & EdgeListGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == BellmanFordShortestPath<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: AdditiveArithmetic {
            .init(weight: .value)
        }
    }

    extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm {
        /// Selects the closest matching vertex from the completed distance labels.
        @_disfavoredOverload
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> Self where Self == BellmanFordShortestPath<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph & EdgeValuedGraph>() -> Self
        where Self == BellmanFordShortestPath<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Copies the final finite labels into a distance map.
        @_disfavoredOverload
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> Self where Self == BellmanFordShortestPath<G, W>, G.VertexDescriptor: Hashable { .init(weight: weight) }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph & EdgeValuedGraph>() -> Self
        where Self == BellmanFordShortestPath<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestPathsForAllPairsAlgorithm {
        /// Configures repeated single-source searches with `allPairs()`.
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> BellmanFordShortestPath<G, W> where Self == RepeatedSingleSource<BellmanFordShortestPath<G, W>>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        public static func bellmanFord<G: IncidenceGraph & VertexListGraph & EdgeListGraph & EdgeValuedGraph>() -> BellmanFordShortestPath<G, G.Payload>
        where Self == RepeatedSingleSource<BellmanFordShortestPath<G, G.Payload>>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension BellmanFordShortestPath: ShortestDistanceAlgorithm, ShortestDistancesAlgorithm, ShortestPathUntilAlgorithm {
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
        ) -> Self where Self == BellmanFordShortestPath<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func bellmanFord<Graph: IncidenceGraph & EdgeListGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == BellmanFordShortestPath<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: AdditiveArithmetic {
            .init(weight: .value)
        }
    }

    /// A Bellman-Ford shortest path algorithm implementation.
    ///
    /// This struct wraps the core Bellman-Ford algorithm to provide both ShortestPathAlgorithm
    /// and SingleSourceShortestPathAlgorithm interfaces, supporting graphs with negative edge weights.
    ///
    /// - Complexity: O(VE) where V is the number of vertices and E is the number of edges
    public struct BellmanFordShortestPath<
        Graph: IncidenceGraph & EdgeListGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >: ShortestPathAlgorithm, SingleSourceShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The event type for observing algorithm progress.
        public typealias Event = BellmanFord<Graph, Weight>.Event

        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, Weight>
        @usableFromInline var listing: BellmanFord<Graph, Weight>.Listing?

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
        ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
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
            let bellmanFord = BellmanFord(on: graph, edgeWeight: weight)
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

    extension BellmanFordShortestPath: AlgorithmObserving {}

    extension BellmanFordShortestPath: RowListingStrategy {
        func sharingListing(_ vertices: [Graph.VertexDescriptor]) -> Self {
            var copy = self
            copy.listing = .init(vertices)
            return copy
        }
    }
#endif
