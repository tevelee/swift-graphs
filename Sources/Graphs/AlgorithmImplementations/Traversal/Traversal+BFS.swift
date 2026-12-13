extension TraversalAlgorithm where Graph.VertexDescriptor: Hashable {
    /// Creates a breadth-first traversal algorithm.
    ///
    /// - Returns: A BFS traversal algorithm instance.
    @_disfavoredOverload
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BFSSearch<Graph> {
        .init()
    }
}

/// Compatibility name for breadth-first traversal.
public typealias BFSTraversal<Graph: IncidenceGraph> = BFSSearch<Graph> where Graph.VertexDescriptor: Hashable

extension BFSSearch: TraversalAlgorithm {
    /// Performs a breadth-first traversal from the source vertex.
    ///
    /// - Parameters:
    ///   - source: The vertex to start traversal from.
    ///   - graph: The graph to traverse.
    ///   - observation: An optional observation of the traversal progress.
    /// - Returns: The traversal result containing vertices and edges.
    @inlinable
    public func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        traversal().traverse(from: source, in: graph, observation: observation)
    }
}
