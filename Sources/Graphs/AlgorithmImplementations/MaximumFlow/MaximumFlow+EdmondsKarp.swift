#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaximumFlowAlgorithm {
        /// Finds paths with the fewest residual arcs. For stored records, pass `capacity: .value(\.capacity)`.
        ///
        /// - Parameter capacity: The maximum flow each edge can carry.
        /// - Returns: A `EdmondsKarp` strategy using the supplied capacities.
        @inlinable
        public static func edmondsKarp<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == EdmondsKarp<Graph, Flow> {
            .init(capacity: capacity)
        }

        /// Reads each stored number as the edge’s capacity. For one unit per edge, pass `capacity: .unit`.
        ///
        /// Equivalent to passing `capacity: .value` on an `EdgeValuedGraph` whose payload conforms to `AdditiveArithmetic` and `Comparable`.
        @_disfavoredOverload
        @inlinable
        public static func edmondsKarp<Graph: EdgeValuedGraph>() -> Self where Self == EdmondsKarp<Graph, Graph.Payload> {
            .init(capacity: .value)
        }

    }

    extension EdmondsKarp: MaximumFlowAlgorithm {}
#endif
