#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumCutAlgorithm {
        /// Creates a Stoer-Wagner minimum cut algorithm.
        ///
        /// - Parameter weight: A nonnegative weight for each link. A negative weight
        ///   between distinct vertices makes the query return `nil`. Self-loops are ignored.
        /// - Returns: A new Stoer-Wagner minimum cut algorithm
        @inlinable
        public static func stoerWagner<Graph: IncidenceGraph & VertexListGraph, Weight>(
            weight: CostDefinition<Graph, Weight>
        ) -> Self where Self == StoerWagner<Graph, Weight>, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
            .init(weight: weight)
        }

        /// Uses each edge's stored value as the weight, the same as passing `weight: .value`.
        /// A negative value between distinct vertices makes the query return `nil`.
        @_disfavoredOverload
        @inlinable
        public static func stoerWagner<Graph: IncidenceGraph & VertexListGraph & EdgeValuedGraph>() -> Self
        where Self == StoerWagner<Graph, Graph.Payload>, Graph.VertexDescriptor: Hashable, Graph.EdgeDescriptor: Hashable {
            .init(weight: .value)
        }
    }

    extension StoerWagner: MinimumCutAlgorithm {}
#endif
