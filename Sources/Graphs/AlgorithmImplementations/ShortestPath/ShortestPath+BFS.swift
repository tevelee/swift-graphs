extension ShortestPathAlgorithm where Self: ShortestDistanceAlgorithm & ShortestDistancesAlgorithm {
    /// Finds a path with the fewest edges using breadth-first search.
    @_disfavoredOverload
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }

    /// The same strategy as `bfs()`, spelled out.
    @_disfavoredOverload
    @inlinable
    public static func breadthFirst<Graph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }
}

extension BreadthFirstSearch: ShortestPathUntilAlgorithm {
    /// Finds the first goal in breadth-first order. An observed search yields the goal's usual visit events.
    @inlinable
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        guard let goal = iterator.firstGoal(until: condition) else { return nil }
        return iterator.discoveredPath(to: goal.currentVertex)
    }
}
