#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    /// Union-Find based connected components algorithm.
    ///
    /// This algorithm finds connected components using the Union-Find data structure.
    /// It processes edges to union vertices and then groups them by their root.
    ///
    /// - Complexity: O(V + E α(V)) where V is the number of vertices, E is the number of edges, and α is the inverse Ackermann function
    public struct UnionFindConnectedComponentsAlgorithm<Graph: IncidenceGraph & VertexListGraph>: ConnectedComponentsAlgorithm
    where Graph.VertexDescriptor: Hashable {
        /// Creates a new Union-Find connected components algorithm.
        @inlinable
        public init() {}

        @inlinable
        public func connectedComponents(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> ConnectedComponentsResult<Graph.VertexDescriptor> {
            let unionFind = UnionFindConnectedComponentsRun(on: graph)
            return unionFind.connectedComponents(observation: observation)
        }
    }

    extension ConnectedComponentsAlgorithm {
        /// Creates a Union-Find connected components algorithm.
        ///
        /// - Returns: A new Union-Find connected components algorithm
        @inlinable
        public static func unionFind<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == UnionFindConnectedComponentsAlgorithm<Graph>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
