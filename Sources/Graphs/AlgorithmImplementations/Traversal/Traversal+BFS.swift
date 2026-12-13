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
        var vertices: [Graph.VertexDescriptor] = []
        var edges: [Graph.EdgeDescriptor] = []

        let collector = AlgorithmObservation<Event> { event in
            switch event {
                case .vertexExamined(let vertex): vertices.append(vertex)
                case .edgeExamined(let edge): edges.append(edge)
                default: break
            }
        }
        for _ in search(from: source, in: graph, observation: collector.followed(by: observation)) {}
        return TraversalResult(vertices: vertices, edges: edges)
    }
}
