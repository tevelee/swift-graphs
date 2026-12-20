#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm where Self: SingleSourceShortestPathAlgorithm {
        /// Selects one path from an SPFA run. A reachable negative cycle invalidates the result.
        public static func spfa<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == SPFAShortestPath<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        public static func spfa<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == SPFAShortestPath<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestDistanceAlgorithm where Self: ShortestDistancesAlgorithm {
        /// Selects the closest matching vertex from the completed distance labels.
        @_disfavoredOverload
        public static func spfa<G: IncidenceGraph & VertexListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> Self where Self == SPFAShortestPath<G, W>, G.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        public static func spfa<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == SPFAShortestPath<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestDistancesAlgorithm {
        /// Copies the final finite labels into a distance map.
        @_disfavoredOverload
        public static func spfa<G: IncidenceGraph & VertexListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> Self where Self == SPFAShortestPath<G, W>, G.VertexDescriptor: Hashable { .init(weight: weight) }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        public static func spfa<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == SPFAShortestPath<G, G.Payload>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension ShortestPathsForAllPairsAlgorithm {
        /// Configures repeated single-source searches with `allPairs()`.
        public static func spfa<G: IncidenceGraph & VertexListGraph, W: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<G, W>
        ) -> SPFAShortestPath<G, W> where Self == RepeatedSingleSource<SPFAShortestPath<G, W>>, G.VertexDescriptor: Hashable { .init(weight: weight) }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        public static func spfa<G: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> SPFAShortestPath<G, G.Payload>
        where Self == RepeatedSingleSource<SPFAShortestPath<G, G.Payload>>, G.VertexDescriptor: Hashable, G.Payload: AdditiveArithmetic & Comparable {
            .init(weight: .value)
        }
    }

    extension SPFAShortestPath: ShortestDistanceAlgorithm, ShortestDistancesAlgorithm, ShortestPathUntilAlgorithm {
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
        ) -> Self where Self == SPFAShortestPath<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func spfa<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == SPFAShortestPath<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: AdditiveArithmetic {
            .init(weight: .value)
        }
    }

    /// An SPFA shortest path algorithm implementation.
    ///
    /// This struct wraps the core SPFA algorithm to provide a SingleSourceShortestPathAlgorithm interface,
    /// making it easy to compute shortest paths from a single source in graphs with negative weights.
    /// SPFA is a queue-based optimization of Bellman-Ford. Rows from the same iterator share
    /// outgoing edges as they are reached, even when the input can only be read once.
    ///
    /// - Complexity: Average case O(V + E), worst case O(VE + V), using O(V + E) space.
    public struct SPFAShortestPath<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >: SingleSourceShortestPathAlgorithm, ShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The event type for observing algorithm progress.
        public typealias Event = SPFA<Graph, Weight>.Event

        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, Weight>
        @usableFromInline var listing: SPFA<Graph, Weight>.Listing?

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
            let spfa = SPFA(on: graph, edgeWeight: weight)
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

    extension SPFAShortestPath: AlgorithmObserving {}

    extension SPFAShortestPath: RowListingStrategy {
        func sharingListing(_ vertices: [Graph.VertexDescriptor]) -> Self {
            var copy = self
            copy.listing = .init(vertices)
            return copy
        }
    }
#endif
