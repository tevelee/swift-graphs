#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaximumFlowAlgorithm {
        /// Uses breadth-first search by default. For stored records, pass `capacity: .value(\.capacity)`.
        ///
        /// For integral capacities, select depth-first search with `augmentingPaths(using: .dfs())`.
        ///
        /// - Parameter capacity: The maximum flow each edge can carry.
        /// - Returns: A `FordFulkerson` strategy using the supplied capacities.
        @inlinable
        public static func fordFulkerson<Graph, Flow>(
            capacity: CostDefinition<Graph, Flow>
        ) -> Self where Self == FordFulkerson<Graph, Flow> {
            .init(capacity: capacity)
        }

        /// Reads each stored number as the edge’s capacity. For one unit per edge, pass `capacity: .unit`.
        ///
        /// Equivalent to passing `capacity: .value` on an `EdgeValuedGraph` whose payload conforms to `AdditiveArithmetic` and `Comparable`.
        @_disfavoredOverload
        @inlinable
        public static func fordFulkerson<Graph: EdgeValuedGraph>() -> Self where Self == FordFulkerson<Graph, Graph.Payload> {
            .init(capacity: .value)
        }

    }

    extension FordFulkerson: MaximumFlowAlgorithm {}
#endif
