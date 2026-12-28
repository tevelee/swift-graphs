/// A rooted tree of immediate dominators within the reachable graph.
///
/// Each edge describes a dominance relationship. Its endpoints need not be adjacent
/// in the input graph. The subtree at a vertex contains exactly the destinations
/// that become unreachable when that vertex is removed, including the vertex itself.
public typealias DominatorTree<Vertex: Hashable> = IndexedRootedTree<InlineGraph<Vertex, SimpleEdge<Vertex>>>

/// The immediate dominator relationships across all reachable components.
public typealias DominatorForest<Vertex: Hashable> = IndexedRootedForest<InlineGraph<Vertex, SimpleEdge<Vertex>>>

/// A strategy for finding the immediate dominator of each reachable vertex.
public protocol DominatorsAlgorithm<Graph>: AlgorithmObserving where Graph.VertexDescriptor: Hashable {
    /// The graph to analyze.
    associatedtype Graph: IncidenceGraph

    /// Returns one tree per reachable vertex without a strict dominator.
    /// A single entry produces a single tree. Returns nil if interrupted.
    func dominatorForest(
        from entries: some Sequence<Graph.VertexDescriptor>,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> DominatorForest<Graph.VertexDescriptor>?
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Finds the vertices that every path from the entry to a given vertex must visit.
    /// The Connectivity trait provides `.iterative()`.
    /// Supply a valid entry and a finite reachable subgraph.
    @inlinable
    public func dominatorTree(
        from entry: VertexDescriptor,
        using algorithm: some DominatorsAlgorithm<Self>
    ) -> DominatorTree<VertexDescriptor>? {
        dominatorForest(from: [entry], using: algorithm)?.trees.first
    }

    /// Finds dominance relationships across paths starting at any supplied entry.
    /// The Connectivity trait provides `.iterative()`.
    /// Supply finite, valid entries and a finite reachable region.
    @inlinable
    public func dominatorForest(
        from entries: some Sequence<VertexDescriptor>,
        using algorithm: some DominatorsAlgorithm<Self>
    ) -> DominatorForest<VertexDescriptor>? {
        algorithm.dominatorForest(from: entries, in: self, observation: nil)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        /// Returns the immediate dominators of vertices reachable from the entry.
        ///
        /// Supply a valid entry with finitely many reachable vertices and edges.
        /// The root is the entry. A strict ancestor of a vertex lies on every path
        /// from the entry to that vertex. Returns nil if interrupted.
        ///
        /// - Complexity: One DFS followed by iterative refinement in reverse postorder.
        ///   See ``IterativeDominators`` for the bounds.
        @inlinable
        public func dominatorTree(from entry: VertexDescriptor) -> DominatorTree<VertexDescriptor>? {
            dominatorTree(from: entry, using: .iterative())
        }

        /// Returns one tree for each reachable vertex with no strict dominator.
        ///
        /// Every entry is a root. A junction reached independently from several
        /// entries can also be a root. Entries appear first, in first occurrence
        /// order. No entries produce an empty forest. Returns nil if interrupted.
        /// Supply valid entries and a finite reachable region.
        @inlinable
        public func dominatorForest(from entries: some Sequence<VertexDescriptor>) -> DominatorForest<VertexDescriptor>? {
            dominatorForest(from: entries, using: .iterative())
        }
    #endif
}

extension ObservedAlgorithm: DominatorsAlgorithm where Base: DominatorsAlgorithm {
    /// Forwards attached observers to the selected algorithm.
    @inlinable
    public func dominatorForest(
        from entries: some Sequence<Base.Graph.VertexDescriptor>,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Event>?
    ) -> DominatorForest<Base.Graph.VertexDescriptor>? {
        base.dominatorForest(from: entries, in: graph, observation: combinedObservation(observation))
    }
}
