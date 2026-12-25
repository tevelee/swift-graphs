extension TraversalAlgorithm {
    /// Creates an iteratively deepening DFS traversal algorithm.
    ///
    /// - Parameter maxDepth: The maximum depth to traverse, or nil for unlimited.
    /// - Returns: An iteratively deepening DFS traversal algorithm instance.
    @_disfavoredOverload
    @inlinable
    public static func iterativelyDeepeningDFS<Graph>(maxDepth: UInt? = nil) -> Self where Self == IterativelyDeepeningDepthFirstSearch<Graph> {
        .init(maxDepth: maxDepth)
    }
}

extension IterativelyDeepeningDepthFirstSearch: TraversalAlgorithm {
    /// Performs an iteratively deepening DFS traversal from the source vertex.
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
        var discovered: Set<Graph.VertexDescriptor> = []
        let cancellation = GraphCancellation(Graph.self)
        let collector = AlgorithmObservation<Event> { event in
            switch event {
                case .vertexDiscovered(let vertex):
                    guard discovered.insert(vertex).inserted, !cancellation.hasRunOut else { return }
                    vertices.append(vertex)
                case .treeEdgeTraversed(let edge):
                    edges.append(edge)
                default: break
            }
            observation?.receive(event)
        }
        var passes = IterativeDeepeningPasses(
            graph: graph,
            source: source,
            observation: collector,
            shouldTraverse: shouldTraverse,
            maxDepth: maxDepth,
            recordsResults: false
        )
        while passes.advance() != nil {}
        guard !cancellation.hasRunOut else { return .init(vertices: [], edges: []) }
        return TraversalResult(vertices: vertices, edges: edges)
    }

}
