extension ShortestPathAlgorithm {
    /// Finds a path with the fewest edges using breadth-first search.
    @_disfavoredOverload
    @inlinable
    public static func bfs<Graph>() -> Self where Self == BFSSearch<Graph> {
        .init()
    }
}

extension BFSSearch: ShortestPathUntilAlgorithm {
    /// Finds the first goal in breadth-first order. An observed search yields the goal's usual visit events.
    public func shortestPath(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>? {
        var iterator = search(from: source, in: graph, observation: observation).makeIterator()
        return iterator.firstPath(until: condition)
    }
}

extension BFSSearch: ShortestPathWithDistanceAlgorithm {
    /// Returns the path selected by this search and counts its edges.
    public func shortestPathWithDistance(
        from source: Graph.VertexDescriptor,
        until isGoal: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> (path: Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>, distance: Int)? {
        shortestPath(from: source, until: isGoal, in: graph, observation: observation).map { ($0, $0.edges.count) }
    }
}
