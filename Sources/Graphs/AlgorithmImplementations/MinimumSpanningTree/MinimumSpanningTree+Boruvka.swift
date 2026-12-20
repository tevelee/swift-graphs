#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumSpanningTreeAlgorithm where Weight: AdditiveArithmetic {
        /// Creates a Borůvka MST algorithm.
        ///
        /// - Parameter weight: The cost definition for edge weights
        /// - Returns: A new Borůvka MST algorithm
        @inlinable
        public static func boruvka<Graph: EdgeListGraph & IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == Boruvka<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(edgeWeight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        @_disfavoredOverload
        @inlinable
        public static func boruvka<Graph: EdgeListGraph & IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == Boruvka<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable {
            .init(edgeWeight: .value)
        }
    }

    extension Boruvka: MinimumSpanningForestAlgorithm {}
#endif
