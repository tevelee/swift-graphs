/// A connected property algorithm based on graph traversal.
public struct TraversalBasedConnectedPropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph, Traversal: TraversalAlgorithm>
where Graph.VertexDescriptor: Hashable, Traversal.Graph == Graph {
    public typealias Event = Traversal.Event

    @usableFromInline
    let using: Traversal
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
        self.using = traversalAlgorithm
        self.startingVertex = startingVertex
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
        var reached = Set(using.traverse(from: start, in: graph, observation: observation).vertices)
        if reached.count == graph.vertexCount { return true }
        guard root == nil, !graph.isUndirected else { return false }

        // A vertex that can reach the visited region may still be unreachable
        // from the start. Only build the reverse index when we need it.
        let incoming = graph.incomingIncidencesForWeakTraversal()
        var pending = Array(reached)
        while let vertex = pending.popLast() {
            for (_, neighbor) in graph.weakIncidences(of: vertex, incoming: incoming) where reached.insert(neighbor).inserted {
                pending.append(neighbor)
            }
        }
        return reached.count == graph.vertexCount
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
        let result = using.traverse(from: start, in: graph, observation: observation)
        return Set(result.vertices).count == count
    }
}
