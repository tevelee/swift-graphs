/// A connected property algorithm based on graph traversal.
public struct TraversalBasedConnectedPropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph, Traversal: TraversalAlgorithm>
where Graph.VertexDescriptor: Hashable, Traversal.Graph == Graph {
    public typealias Event = Traversal.Event

    @usableFromInline
    let traversal: Traversal
    @usableFromInline
    let startingVertex: (Graph) -> Graph.VertexDescriptor?

    /// Creates a new traversal-based connected property algorithm.
    ///
    /// - Parameters:
    ///   - traversalAlgorithm: The traversal algorithm to use
    ///   - startingVertex: A function that selects the starting vertex for traversal
    @inlinable
    public init(
        using traversalAlgorithm: Traversal,
        startingVertex: @escaping (Graph) -> Graph.VertexDescriptor?
    ) {
        self.traversal = traversalAlgorithm
        self.startingVertex = startingVertex
    }

    /// Requires every vertex to be reachable from this root along outgoing edges.
    public func startingAt(_ root: Graph.VertexDescriptor) -> Self {
        .init(using: traversal) { _ in root }
    }

    /// Checks if the graph is connected using traversal.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional observation of the algorithm progress
    /// - Returns: `true` if the graph is connected, `false` otherwise
    @inlinable
    public func isConnected(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        guard graph.vertexCount > 1 else { return true }
        let root = startingVertex(graph)
        guard let start = root ?? graph.vertices().first(where: { _ in true }) else { return true }

        // Reaching everyone is sufficient for weak connectivity. A supplied root
        // asks the stronger, directed question and only uses this traversal.
        let reached = reachedVertices(in: graph, from: start, observation: observation)
        if reached.count == graph.vertexCount { return true }
        guard root == nil, !graph.isUndirected else { return false }

        // A vertex that can reach the visited region may still be unreachable
        // from the start. Only build the reverse index when we need it.
        let weak = WeakIncidenceGraph(graph)
        return weak.reachableVertices(fromAnyOf: reached).count == graph.vertexCount
    }

    /// Traverses from the supplied start and checks how many distinct vertices were reachable.
    @inlinable
    public func areIncidentVerticesConnected(
        in graph: Graph,
        from start: Graph.VertexDescriptor,
        count: Int,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        guard count > 1 else { return true }
        return reachedVertices(in: graph, from: start, observation: observation).count == count
    }

    @inlinable
    func reachedVertices(
        in graph: Graph,
        from start: Graph.VertexDescriptor,
        observation: AlgorithmObservation<Event>?
    ) -> Set<Graph.VertexDescriptor> {
        Set(graph.traverse(from: start, using: traversal, observation: observation).vertices)
    }
}
