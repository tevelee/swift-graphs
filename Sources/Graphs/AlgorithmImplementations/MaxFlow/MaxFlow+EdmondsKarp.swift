#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaxFlowAlgorithm {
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

    }

    extension EdmondsKarp: MaxFlowAlgorithm {}
#endif
