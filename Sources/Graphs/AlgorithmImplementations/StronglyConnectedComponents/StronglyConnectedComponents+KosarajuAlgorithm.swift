#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// Kosaraju's algorithm for finding strongly connected components.
    ///
    /// Kosaraju's algorithm finds strongly connected components in a directed graph
    /// by performing two depth-first searches: first on the original graph to get
    /// finish times, then on the transposed graph in reverse finish time order.
    ///
    /// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
    public struct KosarajuStronglyConnectedComponentsAlgorithm<Graph: BidirectionalGraph & VertexListGraph>: StronglyConnectedComponentsAlgorithm
    where Graph.VertexDescriptor: Hashable {
        /// Creates a new Kosaraju SCC algorithm.
        @inlinable
        public init() {}

        @inlinable
        public func stronglyConnectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> {
            let kosaraju = KosarajuRun(on: graph)
            return kosaraju.stronglyConnectedComponents(observation: observation)
        }
    }

    extension StronglyConnectedComponentsAlgorithm {
        /// Creates a Kosaraju SCC algorithm.
        ///
        /// - Returns: A new Kosaraju SCC algorithm
        @inlinable
        public static func kosaraju<Graph: BidirectionalGraph & VertexListGraph>() -> Self
        where Self == KosarajuStronglyConnectedComponentsAlgorithm<Graph>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
