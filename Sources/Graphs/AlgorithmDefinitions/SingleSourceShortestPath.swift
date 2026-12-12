/// A protocol for algorithms that compute shortest paths from a single source to all reachable vertices.
///
/// Single-source shortest path algorithms find the shortest distances from one vertex to all others
/// in a weighted graph. Different algorithms handle different weight constraints — for example,
/// SPFA and Bellman-Ford support negative edge weights, while Dijkstra requires non-negative weights.
public protocol SingleSourceShortestPathAlgorithm<Graph, Weight>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The weight type used for edge weights.
    associatedtype Weight: AdditiveArithmetic & Comparable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Computes shortest paths from a single source vertex to all reachable vertices.
    ///
    /// - Parameters:
    ///   - source: The source vertex to compute shortest paths from.
    ///   - graph: The graph to compute shortest paths in.
    ///   - observation: An optional algorithm observation.
    /// - Returns: The shortest paths from the source to all reachable vertices.
    func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>
}

/// A result containing shortest paths from a single source vertex.
public struct SingleSourceShortestPaths<Vertex: Hashable, Edge, Weight: AdditiveArithmetic & Comparable> {
    /// The source of this search, if supplied when the result was constructed.
    public let source: Vertex?
    /// The distances from the source to each vertex.
    public let distances: [Vertex: Cost<Weight>]
    /// The predecessor edges for reconstructing paths.
    public let predecessors: [Vertex: Edge?]
    /// Whether a negative cycle was detected.
    public let hasNegativeCycle: Bool

    /// Creates a new single-source shortest paths result.
    ///
    /// - Parameters:
    ///   - distances: The distances from the source to each vertex.
    ///   - predecessors: The predecessor edges for reconstructing paths.
    ///   - hasNegativeCycle: Whether a negative cycle was detected.
    @inlinable
    public init(distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?], hasNegativeCycle: Bool) {
        self.init(source: nil, distances: distances, predecessors: predecessors, hasNegativeCycle: hasNegativeCycle)
    }

    /// Creates a shortest-path result rooted at the supplied source.
    @inlinable
    public init(source: Vertex?, distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?], hasNegativeCycle: Bool) {
        self.source = source
        self.distances = distances
        self.predecessors = predecessors
        self.hasNegativeCycle = hasNegativeCycle
    }

    /// Gets the distance from the source to a vertex.
    ///
    /// - Parameter vertex: The destination vertex.
    /// - Returns: The distance to the vertex, or `nil` if the vertex is not in the result.
    @inlinable
    public func distance(to vertex: Vertex) -> Cost<Weight>? {
        distances[vertex]
    }

    /// Reconstructs a path from the saved source using the original graph and its edge descriptors.
    /// Returns nil for an unreachable destination, a negative cycle, or a result created without a source.
    @inlinable
    public func path(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> Path<Vertex, Edge>? {
        guard let source else { return nil }
        return path(from: source, to: destination, in: graph)
    }

    @inlinable
    func rooted(at source: Vertex) -> Self {
        Self(source: source, distances: distances, predecessors: predecessors, hasNegativeCycle: hasNegativeCycle)
    }

    /// Gets the shortest path from the source to a destination vertex.
    ///
    /// - Parameters:
    ///   - source: The source used for the search. If the result has a saved source, these must match.
    ///   - destination: The destination vertex.
    ///   - graph: The graph to reconstruct the path in.
    /// - Returns: The shortest path, or `nil` if no path exists or a negative cycle was detected.
    @inlinable
    public func path(from source: Vertex, to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> Path<Vertex, Edge>? {
        if let savedSource = self.source, savedSource != source { return nil }
        guard !hasNegativeCycle else { return nil }
        guard case .finite = distances[destination] else { return nil }

        var current = destination
        var vertices: [Vertex] = [destination]
        var edges: [Edge] = []

        while current != source {
            guard edges.count < predecessors.count, let edge = predecessors[current], let edge,
                graph.destination(of: edge) == current
            else { return nil }
            edges.append(edge)
            guard let predecessor = graph.source(of: edge) else { return nil }
            vertices.append(predecessor)
            current = predecessor
        }

        vertices.reverse()
        edges.reverse()

        return Path(
            source: source,
            destination: destination,
            vertices: vertices,
            edges: edges
        )
    }
}

extension SingleSourceShortestPaths: Sendable where Vertex: Sendable, Edge: Sendable, Weight: Sendable {}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Computes shortest paths from a single source vertex using the specified algorithm.
    ///
    /// - Parameters:
    ///   - source: The source vertex to compute shortest paths from.
    ///   - algorithm: The algorithm to use for computing shortest paths.
    /// - Returns: The shortest paths from the source to all reachable vertices.
    @inlinable
    public func shortestPaths<Weight: AdditiveArithmetic & Comparable>(
        from source: VertexDescriptor,
        using algorithm: some SingleSourceShortestPathAlgorithm<Self, Weight>
    ) -> SingleSourceShortestPaths<VertexDescriptor, EdgeDescriptor, Weight> {
        algorithm.shortestPaths(from: source, in: self)
    }
}

extension ObservedAlgorithm: SingleSourceShortestPathAlgorithm
where Base: SingleSourceShortestPathAlgorithm {
    @inlinable
    public func shortestPaths(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> SingleSourceShortestPaths<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Weight> {
        base.shortestPaths(from: source, in: graph, observation: self.observation.followed(by: observation)).rooted(at: source)
    }
}

extension SingleSourceShortestPathAlgorithm {
    /// Computes single-source shortest paths without observing algorithm events.
    @inlinable
    public func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph
    ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
        shortestPaths(from: source, in: graph, observation: nil).rooted(at: source)
    }
}
