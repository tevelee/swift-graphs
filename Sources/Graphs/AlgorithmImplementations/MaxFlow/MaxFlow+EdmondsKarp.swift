#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaxFlowAlgorithm {
        /// Creates an Edmonds-Karp maximum flow algorithm.
        ///
        /// - Parameter capacityCost: The capacity cost definition for edge capacities.
        /// - Returns: An Edmonds-Karp maximum flow algorithm instance.
        @inlinable
        public static func edmondsKarp<Graph, Flow>(
            capacity capacityCost: CostDefinition<Graph, Flow>
        ) -> Self where Self == EdmondsKarp<Graph, Flow> {
            .init(capacityCost: capacityCost)
        }

        /// Compatibility spelling for the `edmondsKarp(capacity:)` factory.
        @inlinable
        public static func edmondsKarp<Graph, Flow>(
            capacityCost: CostDefinition<Graph, Flow>
        ) -> Self where Self == EdmondsKarp<Graph, Flow> {
            .edmondsKarp(capacity: capacityCost)
        }
    }

    extension EdmondsKarp: MaxFlowAlgorithm {}
#endif
