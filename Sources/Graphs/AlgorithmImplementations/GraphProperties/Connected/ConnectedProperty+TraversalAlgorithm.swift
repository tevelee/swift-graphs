extension ConnectedPropertyAlgorithm {
    /// Creates a traversal-based connected property algorithm.
    ///
    /// - Parameters:
    ///   - algorithm: The traversal algorithm to use
    ///   - startingVertex: Supply a root to require directed reachability. Omit it for weak connectivity.
    /// - Returns: A new traversal-based connected property algorithm
    @inlinable
    public static func traversing<Graph, Traversal>(
        using algorithm: Traversal,
        startingVertex: Graph.VertexDescriptor? = nil
    ) -> Self where Self == TraversalBasedConnectedProperty<Graph, Traversal> {
        .init(using: algorithm) { _ in startingVertex }
    }

    /// Creates a DFS-based connected property algorithm.
    ///
    /// - Returns: A new DFS-based connected property algorithm
    @inlinable
    public static func dfs<Graph>() -> Self where Self == TraversalBasedConnectedProperty<Graph, OrderedDepthFirstSearch<Graph>> {
        .init(unrestricted: .dfs())
    }

    /// The same strategy as `dfs()`, spelled out.
    @inlinable
    public static func depthFirst<Graph>() -> Self where Self == TraversalBasedConnectedProperty<Graph, OrderedDepthFirstSearch<Graph>> {
        .init(unrestricted: .dfs())
    }

    /// Creates a BFS-based connected property algorithm.
    ///
    /// - Returns: A new BFS-based connected property algorithm
    @inlinable
    public static func bfs<Graph>() -> Self where Self == TraversalBasedConnectedProperty<Graph, BreadthFirstSearch<Graph>> {
        .init(unrestricted: .bfs())
    }

    /// The same strategy as `bfs()`, spelled out.
    @inlinable
    public static func breadthFirst<Graph>() -> Self where Self == TraversalBasedConnectedProperty<Graph, BreadthFirstSearch<Graph>> {
        .init(unrestricted: .bfs())
    }
}

extension TraversalBasedConnectedProperty: ConnectedPropertyAlgorithm {}
