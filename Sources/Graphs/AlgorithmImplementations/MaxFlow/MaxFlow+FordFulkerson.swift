#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaxFlowAlgorithm {
        /// Creates a Ford-Fulkerson maximum flow algorithm.
        ///
        /// - Parameter capacityCost: The capacity cost definition for edge capacities.
        /// - Returns: A Ford-Fulkerson maximum flow algorithm instance.
        @inlinable
        public static func fordFulkerson<Graph, Flow>(
            capacity capacityCost: CostDefinition<Graph, Flow>
        ) -> Self where Self == FordFulkerson<Graph, Flow> {
            .init(capacityCost: capacityCost)
        }

        /// Compatibility spelling for the `fordFulkerson(capacity:)` factory.
        @inlinable
        public static func fordFulkerson<Graph, Flow>(
            capacityCost: CostDefinition<Graph, Flow>
        ) -> Self where Self == FordFulkerson<Graph, Flow> {
            .fordFulkerson(capacity: capacityCost)
        }
    }

    extension FordFulkerson: MaxFlowAlgorithm {}
#endif
