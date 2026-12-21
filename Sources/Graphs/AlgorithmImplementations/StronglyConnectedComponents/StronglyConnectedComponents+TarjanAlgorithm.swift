#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// Tarjan's algorithm for finding strongly connected components.
    ///
    /// Tarjan's algorithm finds strongly connected components in a directed graph
    /// using a single depth-first search with a stack to track the current path.
    ///
    /// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
    public struct TarjanStronglyConnectedComponentsAlgorithm<Graph: IncidenceGraph & VertexListGraph>: StronglyConnectedComponentsAlgorithm
    where Graph.VertexDescriptor: Hashable {
        /// Creates a new Tarjan SCC algorithm.
        @inlinable
        public init() {}

        @inlinable
        public func stronglyConnectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> StronglyConnectedComponentsResult<Graph.VertexDescriptor> {
            let tarjan = TarjanRun(on: graph)
            return tarjan.stronglyConnectedComponents(observation: observation)
        }
    }

    extension StronglyConnectedComponentsAlgorithm {
        /// Creates a Tarjan SCC algorithm.
        ///
        /// - Returns: A new Tarjan SCC algorithm
        @inlinable
        public static func tarjan<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == TarjanStronglyConnectedComponentsAlgorithm<Graph>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
