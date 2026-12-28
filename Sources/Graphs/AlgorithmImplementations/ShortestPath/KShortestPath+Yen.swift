#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension KShortestPathsAlgorithm where Self: AllPathsAlgorithm, Weight: AdditiveArithmetic {
        /// Creates a Yen k-shortest paths algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: A Yen k-shortest paths algorithm instance.
        @inlinable
        public static func yen<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight>(
            weight: CostDefinition<Graph, EdgeWeight>
        ) -> Self where Self == Yen<Graph, EdgeWeight>, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func yen<Graph: IncidenceGraph & EdgeValuedGraph>() -> Self
        where
            Self == Yen<Graph, Graph.Payload>,
            Graph.VertexDescriptor: Hashable,
            Graph.EdgeDescriptor: Hashable,
            Graph.Payload: NonnegativeWeight
        {
            .init(weight: .value)
        }
    }
#endif
