#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension ShortestPathsForAllPairsAlgorithm {
        /// Creates a Johnson algorithm for computing all-pairs shortest paths.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Johnson algorithm instance.
        @inlinable
        public static func johnson<Graph: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Graph, Weight>
        ) -> Johnson<Graph, Weight> where Self == Johnson<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            Johnson(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func johnson<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Johnson<Graph, Graph.Payload>
        where Self == Johnson<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.Payload: AdditiveArithmetic & Comparable {
            Johnson(weight: .value)
        }

    }
#endif
