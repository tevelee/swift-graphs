#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaxFlowAlgorithm {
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

    }

    extension FordFulkerson: MaxFlowAlgorithm {}
#endif
