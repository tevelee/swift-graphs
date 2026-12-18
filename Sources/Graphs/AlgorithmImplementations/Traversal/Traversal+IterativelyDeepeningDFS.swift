extension IterativelyDeepeningDFSSearch: TraversalAlgorithm {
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
        let collector = AlgorithmObservation<Event> { event in
            switch event {
                case .vertexDiscovered(let vertex):
                    guard discovered.insert(vertex).inserted else { return }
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
        return TraversalResult(vertices: vertices, edges: edges)
    }

}
