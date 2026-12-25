extension BreadthFirstSearch: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph {
    /// Hop counts in a saved breadth-first tree.
    public typealias Weight = Int

    /// Records hop counts and predecessor edges, including infinite distances for unreachable vertices.
    @inlinable
    public func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    )
        -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int>
    {
        search(from: source, in: graph, observation: observation).savedPaths(
            from: source,
            listing: rows?.vertices,
            distance: { Int($0) },
            exhausted: \.exhausted
        )
    }
}

extension SingleSourceShortestPathAlgorithm {
    /// Saves hop counts and predecessor edges with `graph.shortestPaths(from: start, using: .bfs())`.
    @_disfavoredOverload
    @inlinable
    public static func bfs<Graph: VertexListGraph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }

    /// The same strategy as `bfs()`, spelled out.
    @_disfavoredOverload
    @inlinable
    public static func breadthFirst<Graph: VertexListGraph>() -> Self where Self == BreadthFirstSearch<Graph> {
        .init()
    }
}

extension ShortestPathsForAllPairsAlgorithm {
    /// Seeds repeated breadth-first searches with `bfs().allPairs()`.
    @inlinable
    public static func bfs<G: IncidenceGraph & VertexListGraph>() -> BreadthFirstSearch<G>
    where Self == RepeatedSingleSource<BreadthFirstSearch<G>>, G.VertexDescriptor: Hashable { .init() }

    /// The same strategy as `bfs()`, spelled out.
    @inlinable
    public static func breadthFirst<G: IncidenceGraph & VertexListGraph>() -> BreadthFirstSearch<G>
    where Self == RepeatedSingleSource<BreadthFirstSearch<G>>, G.VertexDescriptor: Hashable { .init() }
}
