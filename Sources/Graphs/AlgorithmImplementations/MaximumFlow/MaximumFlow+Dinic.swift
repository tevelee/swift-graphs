#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaximumFlowAlgorithm {
        /// Creates a Dinic's maximum flow algorithm.
        ///
        /// - Parameter capacity: The capacity cost definition for edge capacities.
        /// - Returns: A Dinic's maximum flow algorithm instance.
        @inlinable
        public static func dinic<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == Dinic<Graph, Flow> {
            .init(capacity: capacity)
        }

        /// Uses each edge's stored value as the capacity, the same as passing `capacity: .value`.
        @_disfavoredOverload
        @inlinable
        public static func dinic<Graph: EdgeValuedGraph>() -> Self where Self == Dinic<Graph, Graph.Payload> {
            .init(capacity: .value)
        }

    }

    extension Dinic: MaximumFlowAlgorithm {}
#endif
