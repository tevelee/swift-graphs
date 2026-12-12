#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaxFlowAlgorithm {
        /// Creates a Dinic's maximum flow algorithm.
        ///
        /// - Parameter capacityCost: The capacity cost definition for edge capacities.
        /// - Returns: A Dinic's maximum flow algorithm instance.
        @inlinable
        public static func dinic<Graph, Flow>(
            capacity capacityCost: CostDefinition<Graph, Flow>
        ) -> Self where Self == Dinic<Graph, Flow> {
            .init(capacityCost: capacityCost)
        }

        /// Compatibility spelling for the `dinic(capacity:)` factory.
        @inlinable
        public static func dinic<Graph, Flow>(
            capacityCost: CostDefinition<Graph, Flow>
        ) -> Self where Self == Dinic<Graph, Flow> {
            .dinic(capacity: capacityCost)
        }
    }

    extension Dinic: MaxFlowAlgorithm {}
#endif
