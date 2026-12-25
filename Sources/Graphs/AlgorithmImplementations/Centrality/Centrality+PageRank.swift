#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension CentralityAlgorithm {
        /// Creates a PageRank centrality algorithm.
        ///
        /// PageRank measures the importance of vertices based on the structure of incoming links.
        /// It's particularly useful for directed graphs like web graphs.
        ///
        /// - Parameters:
        ///   - dampingFactor: The damping factor (default: 0.85)
        ///   - maxIterations: Maximum number of iterations (default: 100)
        ///   - tolerance: Convergence threshold (default: 1e-6)
        /// - Returns: A new PageRank algorithm
        @inlinable
        public static func pageRank<Graph: IncidenceGraph & VertexListGraph>(
            dampingFactor: Double = 0.85,
            maxIterations: Int = 100,
            tolerance: Double = 1e-6
        ) -> Self where Self == PageRankCentrality<Graph>, Graph.VertexDescriptor: Hashable {
            .init(dampingFactor: dampingFactor, maxIterations: maxIterations, tolerance: tolerance)
        }
    }

    extension PageRankCentrality: PageRankAlgorithm {
        /// Writes a score for each vertex and reports how the iteration ended.
        @inlinable
        public func centrality(
            in graph: Graph,
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Event>?
        ) -> PageRankConvergence {
            computation(on: graph).compute(storingIn: &scores, observation: observation)
        }
    }
#endif
