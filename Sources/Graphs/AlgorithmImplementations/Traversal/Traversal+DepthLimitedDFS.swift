extension TraversalAlgorithm {
    /// Shorthand for `.dfs().withinDepth(maxDepth, revisiting: .whenShallower)`.
    @inlinable
    public static func depthLimitedDFS<Graph>(maxDepth: UInt) -> Self where Self == DepthLimitedDFSTraversal<Graph> {
        .init(maxDepth: maxDepth)
    }
}

/// A preorder DFS traversal that reopens finished vertices on shorter routes.
/// Use `.dfs().withinDepth(_:revisiting:)` to choose another order or revisit policy.
public struct DepthLimitedDFSTraversal<Graph: IncidenceGraph>: TraversalAlgorithm where Graph.VertexDescriptor: Hashable {
    /// The events published by the underlying search.
    public typealias Event = DepthFirstSearch<Graph>.Event

    /// The maximum depth to traverse.
    public let maxDepth: UInt
    @usableFromInline var traversal: DFSOrderedSearch<Graph>

    /// Creates a preorder traversal with the source at depth zero.
    @inlinable
    public init(maxDepth: UInt) {
        self.maxDepth = maxDepth
        traversal = .dfs().withinDepth(maxDepth, revisiting: .whenShallower)
    }

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (DepthFirstSearch<Graph>.TraversalCandidate) -> Bool) -> Self {
        var copy = self
        copy.traversal = traversal.allowingTraversal(predicate)
        return copy
    }

    /// Collects distinct vertices and the tree edges used to reach them.
    @inlinable
    public func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        traversal.traverse(from: source, in: graph, observation: observation)
    }
}
