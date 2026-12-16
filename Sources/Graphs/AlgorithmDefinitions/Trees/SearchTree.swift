/// A single-source search that selects one parent edge per discovered non-root vertex.
///
/// Strategies preserve their traversal policies, budgets and observation order.
/// A strategy that revisits a vertex records its final parent in the tree.
public protocol SearchTreeAlgorithm<Graph>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    /// Runs the search once and indexes its discoveries. Returns nil if the
    /// source was never discovered or the search was cancelled.
    func searchTree(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> IndexedRootedTree<Graph>?
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Builds the discovery tree of a breadth-first or depth-first search.
    ///
    /// Supply a valid starting vertex. Bound the search on an unbounded graph.
    /// Built-in strategies require equatable edge descriptors to distinguish parallel edges.
    /// The result includes discovered vertices still waiting for expansion when
    /// a budget expires. Its iteration order is tree preorder, even for BFS.
    ///
    /// - Returns: The selected tree, or nil when no vertex was discovered or
    ///   the search was cancelled.
    /// - Complexity: The search plus O(R) expected work and space for R discoveries.
    public func searchTree(
        from source: VertexDescriptor,
        using strategy: some SearchTreeAlgorithm<Self>
    ) -> IndexedRootedTree<Self>? {
        strategy.searchTree(from: source, in: self, observation: nil)
    }
}

extension ObservedAlgorithm: SearchTreeAlgorithm where Base: SearchTreeAlgorithm {
    /// Forwards the attached observers to the same search that builds the tree.
    public func searchTree(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Event>?
    ) -> IndexedRootedTree<Base.Graph>? {
        base.searchTree(from: source, in: graph, observation: combinedObservation(observation))
    }
}
