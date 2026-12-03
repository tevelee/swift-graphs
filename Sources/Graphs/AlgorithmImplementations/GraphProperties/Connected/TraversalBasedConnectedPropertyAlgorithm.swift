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
        // Handle empty graphs
        guard graph.vertexCount > 0 else {
            return true
        }

        // Handle single vertex graphs
        guard graph.vertexCount > 1 else {
            return true
        }

        // Start traversal from the first vertex
        guard let firstVertex = startingVertex(graph) ?? graph.vertices().first(where: { _ in true }) else {
            return true
        }

        return areIncidentVerticesConnected(in: graph, from: firstVertex, count: graph.vertexCount, observation: observation)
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
