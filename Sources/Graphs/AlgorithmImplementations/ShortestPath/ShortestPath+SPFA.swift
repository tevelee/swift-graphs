#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm where Self: SingleSourceShortestPathAlgorithm {
        /// Selects one path from an SPFA run. A reachable negative cycle invalidates the result.
        @inlinable
        public static func spfa<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == SPFA<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func spfa<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == SPFA<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm {
        /// Selects the closest matching vertex from the completed distance labels.
        @_disfavoredOverload
        @inlinable
        public static func spfa<G: IncidenceGraph & VertexListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> Self where Self == SPFA<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func spfa<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == SPFA<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Copies the final finite labels into a distance map.
        @_disfavoredOverload
        @inlinable
        public static func spfa<G: IncidenceGraph & VertexListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> Self where Self == SPFA<G, W>, G.VertexDescriptor: Hashable { .init(weight: weight) }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func spfa<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == SPFA<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestPathsForAllPairsAlgorithm {
        /// Configures repeated single-source searches with `allPairs()`.
        @inlinable
        public static func spfa<G: IncidenceGraph & VertexListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> SPFA<G, W> where Self == RepeatedSingleSource<SPFA<G, W>>, G.VertexDescriptor: Hashable { .init(weight: weight) }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func spfa<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> SPFA<G, G.Payload>
        where Self == RepeatedSingleSource<SPFA<G, G.Payload>>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension SPFA: ShortestDistanceAlgorithm, ShortestDistancesAlgorithm, ShortestPathUntilAlgorithm {
        /// The cost accumulated along a route.
        public typealias Distance = Weight
    }

    extension SingleSourceShortestPathAlgorithm {
        /// Creates an SPFA single-source shortest path algorithm.
        ///
        /// Call `shortestPaths(from:using:)`, then `path(to:in:)` on its result to recover an individual route.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: An SPFA shortest path algorithm instance.
        @inlinable
        public static func spfa<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == SPFA<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func spfa<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == SPFA<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: AdditiveArithmetic {
            .init(weight: .value)
        }
    }

    /// The Shortest Path Faster Algorithm (SPFA) for finding shortest paths in graphs with negative edge weights.
    ///
    /// SPFA is a queue-based optimization of Bellman-Ford. Instead of iterating over all edges V-1 times,
    /// it maintains a FIFO queue of vertices whose distances were updated, relaxing only their outgoing edges.
    /// Each reachable row is read once. Repeated examinations reuse the edges and destinations
    /// but still evaluate the weight and send events in queue order.
    /// A cycle that only seems negative because of rounding does not count as one.
    /// Average case O(V + E), worst case O(VE + V). Uses O(V + E) auxiliary space.
    public struct SPFA<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >: SingleSourceShortestPathAlgorithm, ShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, Weight>
        @usableFromInline var listing: SPFARun<Graph, Weight>.Listing?

        /// Creates a new SPFA shortest path algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, Weight>) {
            self.weight = weight
        }

        /// Computes shortest paths from a single source to all reachable vertices using SPFA.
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
            let spfa = SPFARun(on: graph, edgeWeight: weight)
            let result = spfa.shortestPathsFromSource(source, listing: listing, observation: observation)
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

    extension SPFA: AlgorithmObserving {}

    extension SPFA: RowListingStrategy {
        func sharingListing(_ vertices: [Graph.VertexDescriptor]) -> Self {
            var copy = self
            copy.listing = .init(vertices)
            return copy
        }
    }
#endif
