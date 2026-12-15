/// Compatibility name for a BFS configured to save paths.
public typealias BreadthFirstPaths<Graph: IncidenceGraph & VertexListGraph> = BFSSearch<Graph> where Graph.VertexDescriptor: Hashable

extension BFSSearch: SingleSourceShortestPathAlgorithm where Graph: VertexListGraph {
    /// Hop counts in a saved breadth-first tree.
    public typealias Weight = Int

    /// Records hop counts and predecessor edges, including infinite distances for unreachable vertices.
    public func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    )
        -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int>
    {
        search(from: source, in: graph, observation: observation).savedPaths(from: source, distance: { Int($0) }, exhausted: \.exhausted)
    }
}
extension BFSSearch where Graph: VertexListGraph {
    /// Compatibility spelling. Pass the configured BFS directly to `shortestPaths(from:using:)`.
    public func singleSource() -> BreadthFirstPaths<Graph> { self }
}

extension SingleSourceShortestPathAlgorithm {
    /// Saves hop counts and predecessor edges with `graph.shortestPaths(from: start, using: .bfs())`.
    @_disfavoredOverload
    public static func bfs<Graph: VertexListGraph>() -> Self where Self == BFSSearch<Graph> {
        .init()
    }
}

extension ShortestPathsForAllPairsAlgorithm {
    /// Seeds repeated breadth-first searches with `bfs().allPairs()`.
    public static func bfs<G: IncidenceGraph & VertexListGraph>() -> BFSSearch<G>
    where Self == RepeatedSingleSource<BFSSearch<G>>, G.VertexDescriptor: Hashable { .init() }
}
