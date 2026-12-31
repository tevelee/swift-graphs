#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension CentralityAlgorithm {
        /// Scores vertices by out-degree, counting parallel edges separately.
        ///
        /// - Parameter normalized: Divide by the largest out-degree in the graph when it is positive.
        ///   Pass `false` to keep the counts.
        /// - Returns: A degree centrality strategy with the requested scaling.
        @inlinable
        public static func degree<Graph: IncidenceGraph & VertexListGraph>(
            normalized: Bool = true
        ) -> Self where Self == DegreeCentrality<Graph>, Graph.VertexDescriptor: Hashable {
            .init(normalized: normalized)
        }
    }
#endif
