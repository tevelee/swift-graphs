#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm {
        /// Creates a Floyd-Warshall shortest path algorithm.
        ///
        /// This point query computes the entire all-pairs table. Use `shortestPathsForAllPairs(using:)`
        /// to reuse that work across queries.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Floyd-Warshall shortest path algorithm instance.
        @_disfavoredOverload
        @inlinable
        public static func floydWarshall<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == FloydWarshallAllPairs<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    /// Compatibility name for the shared FloydWarshallAllPairs strategy.
    public typealias FloydWarshallShortestPath<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable> =
        FloydWarshallAllPairs<Graph, Weight> where Graph.VertexDescriptor: Hashable

    extension FloydWarshallAllPairs: ShortestPathAlgorithm {}
#endif
