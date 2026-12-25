#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// DFS-based connected components algorithm.
    ///
    /// This algorithm finds connected components using depth-first search.
    /// Each component includes vertices joined by edges in either direction.
    ///
    /// - Complexity: O(V + E) where V is the number of vertices and E is the number of edges
    public struct DepthFirstConnectedComponents<Graph: IncidenceGraph & VertexListGraph>: ConnectedComponentsAlgorithm, Sendable
    where Graph.VertexDescriptor: Hashable {
        /// Creates a new DFS connected components algorithm.
        @inlinable
        public init() {}

        @inlinable
        public func connectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ConnectedComponentsResult<Graph.VertexDescriptor> {
            let dfs = DepthFirstConnectedComponentsRun(on: graph)
            return dfs.connectedComponents(observation: observation)
        }
    }

    extension ConnectedComponentsAlgorithm {
        /// Creates a DFS connected components algorithm.
        ///
        /// - Returns: A new DFS connected components algorithm
        @inlinable
        public static func dfs<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == DepthFirstConnectedComponents<Graph>, Graph.VertexDescriptor: Hashable {
            .init()
        }

        /// The same strategy as `dfs()`, spelled out.
        @inlinable
        public static func depthFirst<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == DepthFirstConnectedComponents<Graph>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
