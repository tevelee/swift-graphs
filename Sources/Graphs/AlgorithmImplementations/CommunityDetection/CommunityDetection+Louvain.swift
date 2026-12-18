#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    // These graphs can hand an ordering their existing vertex index and rows.
    // Cached edges alone say nothing about a caller-supplied vertex store.
    private protocol StoredCommunityInput {}
    extension KeyedGraph: StoredCommunityInput {}
    extension StorageBackedAdjacencyList: StoredCommunityInput where VertexStore == OrderedVertexStorage, EdgeStore: StoredIncidences {}

    /// Louvain community detection algorithm implementation.
    public struct LouvainCommunityDetectionAlgorithm<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>: CommunityDetectionAlgorithm
    where Graph.VertexDescriptor: Hashable {
        public typealias Event = LouvainCommunityDetection<Graph>.Event

        /// The resolution parameter for modularity optimization.
        public let resolution: Double

        @usableFromInline var strength: CostDefinition<Graph, Double>?

        /// Weights each incidence by its strength. Values must be finite and nonnegative.
        /// Zero-strength links contribute nothing. A later call replaces the definition.
        public func weighted(by strength: CostDefinition<Graph, Double>) -> Self {
            var copy = self
            copy.strength = strength
            return copy
        }

        @usableFromInline var order: LouvainCommunityDetection<Graph>.Ordering?

        /// Visits vertices in this order on every local-move pass. Result groups retain graph order.
        ///
        /// Built-in strategies share the vertex listing and incidence rows with the move pass.
        /// Custom strategies receive the original graph and must support repeatable reads.
        public func ordered(using strategy: some VertexOrderingAlgorithm<Graph>) -> Self where Graph: BidirectionalGraph {
            // Open the strategy before casting the bound method for older runtimes.
            func prepare<Order: IncidenceOrdering>(_ order: Order) -> LouvainCommunityDetection<Graph>.Ordering? {
                // Swift 6.0 and 6.1 diagnose the direct tuple-returning cast as unrelated.
                let method: Any = order.communityOrder
                return method as? LouvainCommunityDetection<Graph>.Ordering
            }
            var copy = self
            if !(Graph.self is any StoredCommunityInput.Type),
                let ordering = strategy as? any IncidenceOrdering, let prepareOrder = prepare(ordering)
            {
                copy.order = prepareOrder
            } else {
                copy.order = { graph, _ in (graph.orderedVertices(using: strategy), nil) }
            }
            return copy
        }

        /// Sets the resolution used to optimize modularity.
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
        public func detectCommunities(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CommunityDetectionResult<Graph.VertexDescriptor> {
            var louvain = LouvainCommunityDetection(on: graph, resolution: resolution)
            louvain.strength = strength
            louvain.order = order
            return louvain.detectCommunities(observation: observation)
        }
    }

    extension CommunityDetectionAlgorithm {
        /// Creates a Louvain community detection algorithm.
        ///
        /// - Parameter resolution: Resolution parameter for modularity optimization (default: 1.0)
        /// - Returns: A new Louvain algorithm
        @inlinable
        public static func louvain<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>(resolution: Double = 1.0) -> Self
        where Self == LouvainCommunityDetectionAlgorithm<Graph>, Graph.VertexDescriptor: Hashable {
            .init(resolution: resolution)
        }
    }
#endif
