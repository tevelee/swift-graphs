#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathAlgorithm {
        /// Creates a Johnson shortest path algorithm.
        ///
        /// This point query computes the entire all-pairs table. Use `shortestPathsForAllPairs(using:)`
        /// to reuse that work across queries.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Johnson shortest path algorithm instance.
        @_disfavoredOverload
        @inlinable
        public static func johnson<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == Johnson<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }
    }

    /// Compatibility name for the shared Johnson strategy.
    public typealias JohnsonShortestPath<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable> =
        Johnson<Graph, Weight> where Graph.VertexDescriptor: Hashable

    extension Johnson: ShortestPathAlgorithm {
        /// Edge costs used for every query.
        public var weight: CostDefinition<Graph, Weight> { edgeWeight }

        /// Creates a reusable strategy with the supplied edge costs.
        @inlinable
        public init(weight: CostDefinition<Graph, Weight>) {
            self.init(edgeWeight: weight)
        }
    }
#endif
