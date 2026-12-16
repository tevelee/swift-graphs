/// A rooted tree of immediate dominators, containing the vertices reachable from an entry.
///
/// Each edge describes a dominance relationship. Its endpoints need not be adjacent
/// in the input graph. The subtree at a vertex contains exactly the destinations
/// that become unreachable when that vertex is removed, including the vertex itself.
public typealias DominatorTree<Vertex: Hashable> = RootedTree<InlineGraph<Vertex, SimpleEdge<Vertex>>>

/// A strategy for finding the immediate dominator of each reachable vertex.
public protocol DominatorTreeAlgorithm<Graph>: AlgorithmObserving where Graph.VertexDescriptor: Hashable {
    /// The graph to analyze.
    associatedtype Graph: IncidenceGraph

    /// Returns the dominance hierarchy rooted at the entry, or nil if interrupted.
    func dominatorTree(
        from entry: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> DominatorTree<Graph.VertexDescriptor>?
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Finds the vertices that every path from the entry must visit, using the supplied strategy.
    /// Supply a valid entry and a finite reachable subgraph.
    public func dominatorTree(
        from entry: VertexDescriptor,
        using algorithm: some DominatorTreeAlgorithm<Self>
    ) -> DominatorTree<VertexDescriptor>? {
        algorithm.dominatorTree(from: entry, in: self, observation: nil)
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
        public func dominatorTree(from entry: VertexDescriptor) -> DominatorTree<VertexDescriptor>? {
            dominatorTree(from: entry, using: .iterative())
        }
    #endif
}

extension ObservedAlgorithm: DominatorTreeAlgorithm where Base: DominatorTreeAlgorithm {
    /// Forwards attached observers to the selected algorithm.
    public func dominatorTree(
        from entry: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Event>?
    ) -> DominatorTree<Base.Graph.VertexDescriptor>? {
        base.dominatorTree(from: entry, in: graph, observation: combinedObservation(observation))
    }
}
