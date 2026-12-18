extension TreePropertyAlgorithm {
    /// Creates a composite tree property algorithm using separate connected and cyclic algorithms.
    ///
    /// Both strategies receive the original graph. Provide repeatable listings and rows
    /// if the checks need to read them more than once.
    ///
    /// - Parameters:
    ///   - connectedAlgorithm: The connected property algorithm to use
    ///   - cyclicAlgorithm: The cyclic property algorithm to use
    /// - Returns: A new composite tree property algorithm
    @inlinable
    public static func composite<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>(
        connectedAlgorithm: some ConnectedPropertyAlgorithm<Graph>,
        cyclicAlgorithm: some CyclicPropertyAlgorithm<Graph>
    ) -> Self where Self == CompositeTreePropertyAlgorithm<Graph> {
        .init(
            connectedAlgorithm: connectedAlgorithm,
            cyclicAlgorithm: cyclicAlgorithm
        )
    }

    /// Checks the edge count and root, then uses DFS to verify that the root reaches every vertex.
    ///
    /// - Returns: A new DFS-based composite tree property algorithm
    @inlinable
    public static func dfs<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>() -> Self where Self == CompositeTreePropertyAlgorithm<Graph> {
        .init(rooted: .dfs())
    }

    /// Checks the edge count and root, then uses BFS to verify that the root reaches every vertex.
    ///
    /// - Returns: A new BFS-based composite tree property algorithm
    @inlinable
    public static func bfs<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>() -> Self where Self == CompositeTreePropertyAlgorithm<Graph> {
        .init(rooted: .bfs())
    }
}

extension CompositeTreePropertyAlgorithm: TreePropertyAlgorithm {}
