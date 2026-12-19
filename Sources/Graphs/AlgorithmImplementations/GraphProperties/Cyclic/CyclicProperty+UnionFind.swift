extension CyclicPropertyAlgorithm {
    /// Uses union-find to reject forests. On directed graphs a potential cycle
    /// is confirmed with DFS so an acyclic orientation stays acyclic.
    /// On an induced subgraph the two passes share the rows read while listing edges.
    /// DFS follows the traversal order when it differs from the edge listing.
    ///
    /// - Returns: A new Union-Find-based cyclic property algorithm
    @inlinable
    public static func unionFind<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>() -> Self
    where Self == UnionFindCyclicPropertyAlgorithm<Graph>, Graph.VertexDescriptor: Hashable {
        .init()
    }
}

extension UnionFindCyclicPropertyAlgorithm: CyclicPropertyAlgorithm {}
