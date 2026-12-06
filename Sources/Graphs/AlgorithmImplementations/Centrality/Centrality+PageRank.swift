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
        ) -> Self where Self == PageRankCentralityAlgorithm<Graph>, Graph.VertexDescriptor: Hashable {
            .init(dampingFactor: dampingFactor, maxIterations: maxIterations, tolerance: tolerance)
        }
    }

    /// A centrality strategy that can write PageRank scores and report convergence.
    public protocol PageRankAlgorithm<Graph>: CentralityAlgorithm {
        func centrality(
            in graph: Graph,
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Event>?
        ) -> PageRankConvergence
    }

    extension PageRankCentralityAlgorithm: PageRankAlgorithm {
        @inlinable
        public func centrality(
            in graph: Graph,
            storingIn scores: inout some MutablePropertyMap<Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Event>?
        ) -> PageRankConvergence {
            computation(on: graph).compute(storingIn: &scores, observation: observation)
        }
    }

    extension ObservedAlgorithm: PageRankAlgorithm where Base: PageRankAlgorithm {
        @inlinable
        public func centrality(
            in graph: Base.Graph,
            storingIn scores: inout some MutablePropertyMap<Base.Graph.VertexDescriptor, Double>,
            observation: AlgorithmObservation<Base.Event>?
        ) -> PageRankConvergence {
            base.centrality(in: graph, storingIn: &scores, observation: self.observation.followed(by: observation))
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Writes raw PageRank probabilities into the supplied map and returns convergence information.
        @inlinable
        public func centrality(
            storingIn scores: inout some MutablePropertyMap<VertexDescriptor, Double>,
            using algorithm: some PageRankAlgorithm<Self>
        ) -> PageRankConvergence {
            algorithm.centrality(in: self, storingIn: &scores, observation: nil)
        }
    }
#endif
