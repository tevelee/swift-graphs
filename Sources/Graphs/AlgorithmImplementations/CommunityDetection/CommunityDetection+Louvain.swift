#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    /// Louvain algorithm for community detection.
    ///
    /// This algorithm moves vertices between neighboring communities to improve resolution-adjusted modularity.
    /// When no single move helps, each community becomes one unit that can join another as a whole. This repeats until
    /// no two communities gain from joining.
    /// Directed graphs use in-degree and out-degree. An undirected view gives the usual undirected modularity.
    /// The algorithm reads links from outgoing rows, including parallel incidences.
    /// It does not need a separate list of edges.
    ///
    /// - Complexity: O(n log n) in typical cases
    public struct Louvain<Graph: IncidenceGraph & VertexListGraph>: CommunityDetectionAlgorithm
    where Graph.VertexDescriptor: Hashable {
        /// The resolution parameter for modularity optimization.
        public let resolution: Double

        @usableFromInline var strength: CostDefinition<Graph, Double>?

        /// Weights each incidence by its strength. Values must be finite and nonnegative.
        /// Zero-strength links contribute nothing. A later call replaces the definition.
        @inlinable
        public func weighted(by strength: CostDefinition<Graph, Double>) -> Self {
            var copy = self
            copy.strength = strength
            return copy
        }

        @usableFromInline var order: LouvainCommunityDetectionRun<Graph>.Ordering?

        /// Visits vertices in this order on every local-move pass. Whole communities move in the order of their
        /// first visited vertices. Result groups retain graph order.
        ///
        /// Built-in strategies share the vertex listing and incidence rows with the move pass.
        /// Custom strategies receive the original graph and must support repeatable reads.
        @inlinable
        public func ordered(using strategy: some VertexOrderingAlgorithm<Graph>) -> Self {
            // Open the strategy before casting the bound method for older runtimes.
            func prepare<Order: IncidenceOrdering>(_ order: Order) -> LouvainCommunityDetectionRun<Graph>.Ordering? {
                // Swift 6.0 and 6.1 diagnose the direct tuple-returning cast as unrelated.
                let method: Any = order.communityOrder
                return method as? LouvainCommunityDetectionRun<Graph>.Ordering
            }
            var copy = self
            if !(Graph.self is any StoredGraphInput.Type),
                let ordering = strategy as? any IncidenceOrdering, let prepareOrder = prepare(ordering)
            {
                copy.order = prepareOrder
            } else {
                copy.order = { graph, _ in (graph.orderedVertices(using: strategy), nil) }
            }
            return copy
        }

        /// Sets the resolution used to optimize modularity.
        @inlinable
        public func withResolution(_ resolution: Double) -> Self {
            var copy = Self(resolution: resolution)
            copy.strength = strength
            copy.order = order
            return copy
        }

        /// Creates a new Louvain community detection algorithm.
        ///
        /// - Parameter resolution: Resolution parameter for modularity optimization
        @inlinable
        public init(resolution: Double = 1.0) {
            self.resolution = resolution
        }

        @inlinable
        public func communities(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CommunityDetectionResult<Graph.VertexDescriptor> {
            var louvain = LouvainCommunityDetectionRun(on: graph, resolution: resolution)
            louvain.strength = strength
            louvain.order = order
            return louvain.communities(observation: observation)
        }
    }

    extension CommunityDetectionAlgorithm {
        /// Creates a Louvain community detection algorithm.
        ///
        /// - Parameter resolution: Resolution parameter for modularity optimization (default: 1.0)
        /// - Returns: A new Louvain algorithm
        @inlinable
        public static func louvain<Graph: IncidenceGraph & VertexListGraph>(resolution: Double = 1.0) -> Self
        where Self == Louvain<Graph>, Graph.VertexDescriptor: Hashable {
            .init(resolution: resolution)
        }
    }
#endif
