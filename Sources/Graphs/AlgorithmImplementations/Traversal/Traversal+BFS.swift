extension TraversalAlgorithm where Self: SearchAlgorithm {
    /// Creates a breadth-first traversal algorithm.
    ///
    /// - Returns: A BFS traversal algorithm instance.
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }

    /// The same strategy as `bfs()`, spelled out.
    @inlinable
    public static func breadthFirst<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }
}

extension BreadthFirstSearch: TraversalAlgorithm {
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
        // Preserve the full event stream, replay cursor, budgets and snapshot policies.
        // Plain traversals need only the examined vertices and edges.
        if observation == nil, !hasBudget, rows == nil {
            switch policy {
                case nil: return collect(from: source, in: graph, allowingStep: nil)
                case .endpoints(let allows): return collect(from: source, in: graph, allowingStep: allows)
                case .contextual: break
            }
        }
        return traversal().traverse(from: source, in: graph, observation: observation)
    }

    @inlinable
    func collect(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        allowingStep: ((Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool)?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        var distances = SparsePropertyMap<Graph.VertexDescriptor, Int>()
        var vertices: [Graph.VertexDescriptor] = []
        var edges: [Graph.EdgeDescriptor] = []
        breadthFirstDistances(
            fromAnyOf: CollectionOfOne(source),
            storingIn: &distances,
            entries: { graph.outgoingEdges(of: $0) },
            project: { edge in
                // Examination precedes destination lookup and policy rejection.
                edges.append(edge)
                return graph.destination(of: edge)
            },
            cancellation: GraphCancellation(Graph.self),
            allowingStep: allowingStep,
            onExamination: { vertex in
                vertices.append(vertex)
                return true
            }
        )
        return TraversalResult(vertices: vertices, edges: edges)
    }
}
