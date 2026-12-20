#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumSpanningTreeAlgorithm where Weight: AdditiveArithmetic {
        /// Creates a Kruskal MST algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights
        /// - Returns: A new Kruskal MST algorithm
        @inlinable
        public static func kruskal<Graph: EdgeListGraph & IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == Kruskal<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func kruskal<Graph: EdgeListGraph & IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == Kruskal<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable {
            .init(edgeWeight: .value)
        }
    }

    extension Kruskal: MinimumSpanningForestAlgorithm {}
#endif
