extension BipartitePropertyAlgorithm {
    /// Creates a BFS-based bipartite property algorithm.
    ///
    /// - Returns: A new BFS-based bipartite property algorithm
    @inlinable
    public static func bfs<Graph: IncidenceGraph & VertexListGraph>() -> Self
    where Self == BreadthFirstBipartiteProperty<Graph>, Graph.VertexDescriptor: Hashable {
        .init()
    }
}

extension BreadthFirstBipartiteProperty: BipartitionAlgorithm {}
