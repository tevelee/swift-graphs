#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaximumFlowAlgorithm {
        /// Creates an Edmonds-Karp maximum flow algorithm.
        ///
        /// - Parameter capacity: The capacity cost definition for edge capacities.
        /// - Returns: An Edmonds-Karp maximum flow algorithm instance.
        @inlinable
        public static func edmondsKarp<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == EdmondsKarp<Graph, Flow> {
            .init(capacity: capacity)
        }

        /// Uses each edge's stored value as the capacity, the same as passing `capacity: .value`.
        @_disfavoredOverload
        @inlinable
        public static func edmondsKarp<Graph: EdgeValuedGraph>() -> Self where Self == EdmondsKarp<Graph, Graph.Payload> {
            .init(capacity: .value)
        }

    }

    extension EdmondsKarp: MaximumFlowAlgorithm {}
#endif
