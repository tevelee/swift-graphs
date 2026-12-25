extension BipartitePropertyAlgorithm {
    /// Creates a DFS-based bipartite property algorithm.
    ///
    /// - Returns: A new DFS-based bipartite property algorithm
    @inlinable
    public static func dfs<Graph: IncidenceGraph & VertexListGraph>() -> Self
    where Self == DepthFirstBipartiteProperty<Graph>, Graph.VertexDescriptor: Hashable {
        .init()
    }

    /// The same strategy as `dfs()`, spelled out.
    @inlinable
    public static func depthFirst<Graph: IncidenceGraph & VertexListGraph>() -> Self
    where Self == DepthFirstBipartiteProperty<Graph>, Graph.VertexDescriptor: Hashable {
        .init()
    }
}

extension DepthFirstBipartiteProperty: BipartitionAlgorithm {}
