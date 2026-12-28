#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension CentralityAlgorithm {
        /// Ranks vertices by the scores of their incoming neighbors.
        ///
        /// When the graph only lists outgoing edges, the first iteration scans each
        /// outgoing row once to collect the incoming links.
        ///
        /// - Parameters:
        ///   - maxIterations: Maximum number of iterations (default: 100)
        ///   - tolerance: Convergence threshold (default: 1e-6)
        /// - Returns: A new eigenvector centrality algorithm
        @inlinable
        public static func eigenvector<Graph: IncidenceGraph & VertexListGraph>(
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> Self where Self == EigenvectorCentrality<Graph>, Graph.VertexDescriptor: Hashable {
            .init(maxIterations: maxIterations, tolerance: tolerance)
        }
    }
#endif
