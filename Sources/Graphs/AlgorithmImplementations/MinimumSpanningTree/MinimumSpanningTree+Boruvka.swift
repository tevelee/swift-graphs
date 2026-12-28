#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumSpanningTreeAlgorithm where Weight: AdditiveArithmetic {
        /// Uses Borůvka with the given weights on a graph that lists vertices and supplies outgoing edges.
        ///
        /// - Parameter weight: The cost definition for edge weights
        /// - Returns: A new Borůvka MST algorithm
        @inlinable
        public static func boruvka<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == Boruvka<Graph, Weight>, Graph.VertexDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses stored weights on a graph with a vertex list. Pass `weight: .unit` to count links instead.
        @_disfavoredOverload
        @inlinable
        public static func boruvka<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == Boruvka<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable {
            .init(weight: .value)
        }
    }

    extension Boruvka: MinimumSpanningForestAlgorithm {}
#endif
