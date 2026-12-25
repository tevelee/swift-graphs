#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaximumFlowAlgorithm {
        /// Creates a Ford-Fulkerson maximum flow algorithm.
        ///
        /// - Parameter capacity: The capacity cost definition for edge capacities.
        /// - Returns: A Ford-Fulkerson maximum flow algorithm instance.
        @inlinable
        public static func fordFulkerson<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == FordFulkerson<Graph, Flow> {
            .init(capacity: capacity)
        }

        /// Uses each edge's stored value as the capacity, the same as passing `capacity: .value`.
        @_disfavoredOverload
        @inlinable
        public static func fordFulkerson<Graph: EdgeValuedGraph>() -> Self where Self == FordFulkerson<Graph, Graph.Payload> {
            .init(capacity: .value)
        }

    }

    extension FordFulkerson: MaximumFlowAlgorithm {}
#endif
