extension TraversalAlgorithm {
    /// Creates an iteratively deepening DFS traversal algorithm.
    ///
    /// - Parameter maxDepth: The maximum depth to traverse, or nil for unlimited.
    /// - Returns: An iteratively deepening DFS traversal algorithm instance.
    @inlinable
    public static func iterativelyDeepeningDFS<Graph>(maxDepth: UInt? = nil) -> Self where Self == IterativelyDeepeningDFSTraversal<Graph> {
        .init(maxDepth: maxDepth)
    }
}

/// An iteratively deepening depth-first search traversal algorithm.
///
/// This algorithm performs multiple depth-first searches with increasing depth
/// limits, starting from depth 0. This combines the space efficiency of DFS
/// with the completeness of breadth-first search, making it useful for
/// uninformed search in infinite or very large graphs.
///
/// - Complexity: O(b^d) where b is the branching factor and d is the depth
public struct IterativelyDeepeningDFSTraversal<Graph: IncidenceGraph>: TraversalAlgorithm where Graph.VertexDescriptor: Hashable {
    public typealias Event = DepthFirstSearch<Graph>.Event

    /// The maximum depth to traverse, or nil for unlimited.
    public let maxDepth: UInt?
    @usableFromInline
    let shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?

    /// Creates a new iteratively deepening DFS traversal algorithm.
    ///
    /// - Parameter maxDepth: The maximum depth to traverse, or nil for unlimited.
    @inlinable
    public init(maxDepth: UInt? = nil) {
        self.maxDepth = maxDepth
        self.shouldTraverse = nil
    }

    @inlinable
    init(maxDepth: UInt?, shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?) {
        self.maxDepth = maxDepth
        self.shouldTraverse = shouldTraverse
    }

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (DepthFirstSearch<Graph>.TraversalCandidate) -> Bool) -> Self {
        let earlier = shouldTraverse
        return .init(maxDepth: maxDepth) { candidate in
            (earlier?(candidate) ?? true) && predicate(candidate)
        }
    }

    /// Performs an iteratively deepening DFS traversal from the source vertex.
    ///
    /// - Parameters:
    ///   - source: The vertex to start traversal from.
    ///   - graph: The graph to traverse.
    ///   - observation: An optional observation of the traversal progress.
    /// - Returns: The traversal result containing vertices and edges.
    @inlinable
    public func traverse(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> TraversalResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        var vertices: [Graph.VertexDescriptor] = []
        var edges: [Graph.EdgeDescriptor] = []
        var discovered: Set<Graph.VertexDescriptor> = []
        let collector = AlgorithmObservation<Event> { event in
            switch event {
                case .vertexDiscovered(let vertex):
                    guard discovered.insert(vertex).inserted else { return }
                    vertices.append(vertex)
                case .treeEdgeTraversed(let edge):
                    edges.append(edge)
                default: break
            }
            observation?.receive(event)
        }
        var passes = IterativeDeepeningPasses(
            graph: graph,
            source: source,
            observation: collector,
            shouldTraverse: shouldTraverse,
            maxDepth: maxDepth,
            recordsResults: false
        )
        while passes.advance() != nil {}
        return TraversalResult(vertices: vertices, edges: edges)
    }

}

extension IterativelyDeepeningDFSTraversal: AlgorithmObserving {}
