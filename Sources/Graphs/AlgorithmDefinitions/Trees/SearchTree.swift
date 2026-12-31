/// A single-source search that selects one parent edge per included non-root vertex.
///
/// Strategies preserve their traversal policies, budgets and observation order.
/// A strategy that revisits a vertex records its final parent in the tree.
/// A single-source ``SettledSearch`` can use the default implementation when its
/// source settles first and each remaining vertex settles after its parent.
/// A search that selects its own parent edges can return
/// `IndexedRootedTree(root: source, edges: chosen, in: graph)` when the edges are equatable.
public protocol SearchTreeAlgorithm<Graph>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    /// Runs the search once and indexes the selected edges. Returns nil if the
    /// source was omitted or the search was cancelled.
    func searchTree(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> IndexedRootedTree<Graph>?
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Builds a rooted tree of the routes selected by the search.
    ///
    /// Supply a valid starting vertex. Bound the search on an unbounded graph.
    /// Built-in strategies require equatable edge descriptors to distinguish parallel edges.
    /// BFS and DFS keep discoveries, including the unexpanded BFS frontier.
    /// Dijkstra, uniform-cost search, Dial and 0–1 BFS keep only settled vertices.
    /// Iteration follows tree preorder, even when the search uses a priority queue.
    /// Depth measures hops. Use `shortestPaths(from:using:)` to retain costs.
    ///
    /// - Returns: The selected tree, or nil when the source was omitted or
    ///   the search was cancelled.
    /// - Complexity: The search plus O(R) expected work and space for R discoveries or settlements.
    @inlinable
    public func searchTree(
        from source: VertexDescriptor,
        using strategy: some SearchTreeAlgorithm<Self>
    ) -> IndexedRootedTree<Self>? {
        strategy.searchTree(from: source, in: self, observation: nil)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Equatable {
    /// Indexes the depth-first tree selected by `search(from:)`.
    ///
    /// Supply a valid starting vertex on a finite graph. To minimize the number
    /// of edges from the root, pass `using: .bfs()`. Cancellation returns nil.
    @inlinable
    public func searchTree(from source: VertexDescriptor) -> IndexedRootedTree<Self>? {
        searchTree(from: source, using: .dfs())
    }
}

extension ObservedAlgorithm: SearchTreeAlgorithm where Base: SearchTreeAlgorithm {
    /// Forwards the attached observers to the same search that builds the tree.
    @inlinable
    public func searchTree(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Event>?
    ) -> IndexedRootedTree<Base.Graph>? {
        base.searchTree(from: source, in: graph, observation: combinedObservation(observation))
    }
}
