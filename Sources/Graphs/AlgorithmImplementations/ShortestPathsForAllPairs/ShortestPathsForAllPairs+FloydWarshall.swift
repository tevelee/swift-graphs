#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathsForAllPairsAlgorithm where Weight: AdditiveArithmetic {
        /// Creates a Floyd-Warshall algorithm for computing all-pairs shortest paths.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Floyd-Warshall algorithm instance.
        @inlinable
        public static func floydWarshall<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == FloydWarshallAllPairs<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func floydWarshall<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == FloydWarshallAllPairs<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable {
            .init(weight: .value)
        }
    }

    /// Floyd-Warshall algorithm for computing shortest paths between all pairs of vertices.
    ///
    /// The Floyd-Warshall algorithm is a dynamic programming algorithm that finds shortest paths
    /// between all pairs of vertices in a weighted graph. Negative edge weights are supported
    /// when the graph has no negative-weight cycle.
    ///
    /// Floating-point rows are checked against the original edges in travel order.
    /// A row affected by rounding is recomputed with Bellman-Ford.
    ///
    /// - Complexity: O(E + V³) time and O(V²) space. Each recomputed row adds
    ///   O(VA) time for A distinct ordered endpoint pairs.
    public struct FloydWarshallAllPairs<
        Graph: IncidenceGraph & VertexListGraph,
        Weight: AdditiveArithmetic & Comparable
    >: ShortestPathsForAllPairsAlgorithm, ShortestPathAlgorithm
    where
        Graph.VertexDescriptor: Hashable
    {
        /// The cost definition for edge weights.
        public let weight: CostDefinition<Graph, Weight>

        /// Creates a new Floyd-Warshall all-pairs algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        @inlinable
        public init(weight: CostDefinition<Graph, Weight>) {
            self.weight = weight
        }

        /// Computes shortest paths between all pairs of vertices.
        ///
        /// - Parameters:
        ///   - graph: The graph to compute shortest paths for.
        ///   - observation: An optional observation to observe the algorithm's progress.
        /// - Returns: The shortest paths between all pairs of vertices.
        @inlinable
        public func shortestPathsForAllPairs(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> AllPairsShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
            let floydWarshall = FloydWarshallRun(on: graph, edgeWeight: weight)
            return floydWarshall.shortestPathsForAllPairs(observation: observation)
        }
    }

    extension FloydWarshallAllPairs: AlgorithmObserving {}
#endif
