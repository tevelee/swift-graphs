extension CyclicPropertyAlgorithm {
    /// Creates a DFS-based cyclic property algorithm.
    ///
    /// - Returns: A new DFS-based cyclic property algorithm
    @inlinable
    public static func dfs<Graph: IncidenceGraph & VertexListGraph>() -> Self
    where Self == DepthFirstCyclicProperty<Graph>, Graph.VertexDescriptor: Hashable {
        .init()
    }

    /// The same strategy as `dfs()`, spelled out.
    @inlinable
    public static func depthFirst<Graph: IncidenceGraph & VertexListGraph>() -> Self
    where Self == DepthFirstCyclicProperty<Graph>, Graph.VertexDescriptor: Hashable {
        .init()
    }
}

extension DepthFirstCyclicProperty: CyclicPropertyAlgorithm {}
