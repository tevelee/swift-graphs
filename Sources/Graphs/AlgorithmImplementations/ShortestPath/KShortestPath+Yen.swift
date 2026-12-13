#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension KShortestPathsAlgorithm where Weight: AdditiveArithmetic {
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
    }

    /// Compatibility name for the shared Yen strategy.
    public typealias YenKShortestPath<Graph: IncidenceGraph, EdgeWeight: NonnegativeWeight> =
        Yen<Graph, EdgeWeight> where Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable
#endif
