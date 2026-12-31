#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MinimumCostFlowAlgorithm {
        /// Routes flow along successive minimum-cost paths.
        ///
        /// Each augmentation can reroute earlier flow through backward residual arcs.
        /// Observe `.cases().iterationCompleted` for the cumulative flow and cost after each augmentation.
        ///
        /// - Parameters:
        ///   - capacity: A definition of how to extract each edge's capacity.
        ///   - unitCost: A definition of how to extract each edge's per-unit-flow cost.
        /// - Returns: A `SuccessiveShortestPaths` algorithm instance.
        @inlinable
        public static func successiveShortestPaths<Graph, Value>(
            capacity: CostDefinition<Graph, Value>,
            unitCost: CostDefinition<Graph, Value>
        ) -> SuccessiveShortestPaths<Graph, Value>
        where
            Graph: IncidenceGraph & VertexListGraph,
            Value: AdditiveArithmetic & Comparable & SignedNumeric,
            Graph.VertexDescriptor: Hashable,
            Graph.EdgeDescriptor: Hashable,
            Self == SuccessiveShortestPaths<Graph, Value>
        {
            .init(capacity: capacity, unitCost: unitCost)
        }
    }

    extension SuccessiveShortestPaths: MinimumCostFlowAlgorithm {}
#endif
