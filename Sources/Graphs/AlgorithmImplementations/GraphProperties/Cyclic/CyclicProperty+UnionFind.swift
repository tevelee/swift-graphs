extension CyclicPropertyAlgorithm {
    /// Uses union-find to reject forests. On directed graphs a potential cycle
    /// is confirmed with DFS so an acyclic orientation stays acyclic.
    /// Uses the graph's edge list when available. Otherwise, visits outgoing
    /// rows in vertex order, counting each undirected link once. Both passes
    /// share rows when the edge listing reads outgoing edges.
    /// DFS follows the traversal order when it differs from the edge listing.
    ///
    /// - Returns: A new Union-Find-based cyclic property algorithm
    @inlinable
    public static func unionFind<Graph: IncidenceGraph & VertexListGraph>() -> Self
    where Self == UnionFindCyclicProperty<Graph>, Graph.VertexDescriptor: Hashable {
        .init()
    }
}

extension UnionFindCyclicProperty: CyclicPropertyAlgorithm {}
