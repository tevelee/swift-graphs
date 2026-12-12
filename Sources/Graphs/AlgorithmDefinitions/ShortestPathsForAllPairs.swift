/// A protocol for algorithms that compute shortest paths between all pairs of vertices.
public protocol ShortestPathsForAllPairsAlgorithm<Graph, Weight>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The weight type used for edge weights.
    associatedtype Weight: AdditiveArithmetic & Comparable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Computes shortest paths between all pairs of vertices.
    ///
    /// - Parameters:
    ///   - graph: The graph to compute shortest paths for.
    ///   - observation: An optional algorithm observation.
    /// - Returns: The shortest paths between all pairs of vertices.
    func shortestPathsForAllPairs(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> AllPairsShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>
}

/// A result containing shortest paths between all pairs of vertices.
public struct AllPairsShortestPaths<Vertex: Hashable, Edge, Weight: AdditiveArithmetic & Comparable> {
    /// The distances between all pairs of vertices.
    public let distances: [Vertex: [Vertex: Cost<Weight>]]
    /// The incoming edge for each reached, non-source vertex, grouped by source.
    public let predecessors: [Vertex: [Vertex: Edge?]]

    /// Creates a new all-pairs shortest paths result.
    ///
    /// - Parameters:
    ///   - distances: The distances between all pairs of vertices.
    ///   - predecessors: The predecessors for reconstructing paths.
    @inlinable
    public init(distances: [Vertex: [Vertex: Cost<Weight>]], predecessors: [Vertex: [Vertex: Edge?]]) {
        self.distances = distances
        self.predecessors = predecessors
    }

    /// Gets the distance between two vertices.
    ///
    /// - Parameters:
    ///   - source: The source vertex.
    ///   - destination: The destination vertex.
    /// - Returns: The stored distance, including `.infinite` for an unreachable pair, or `nil` for a missing entry.
    @inlinable
    public func distance(from source: Vertex, to destination: Vertex) -> Cost<Weight>? {
        distances[source]?[destination]
    }

    /// Checks if there is a path between two vertices.
    ///
    /// - Parameters:
    ///   - source: The source vertex.
    ///   - destination: The destination vertex.
    /// - Returns: `true` if a path exists, `false` otherwise.
    @inlinable
    public func hasPath(from source: Vertex, to destination: Vertex) -> Bool {
        guard let cost = distances[source]?[destination] else { return false }
        switch cost {
            case .infinite: return false
            case .finite: return true
        }
    }

    /// Gets the shortest path between two vertices.
    ///
    /// - Parameters:
    ///   - source: The source vertex.
    ///   - destination: The destination vertex.
    ///   - graph: The graph to reconstruct the path in.
    /// - Returns: The shortest path, or `nil` if no path exists.
    @inlinable
    public func path(from source: Vertex, to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> Path<Vertex, Edge>? {
        guard hasPath(from: source, to: destination) else { return nil }

        var current = destination
        var vertices = [destination]
        var edges: [Edge] = []
        let row = predecessors[source]
        while current != source {
            // A simple predecessor chain can use each entry at most once.
            guard let row, edges.count < row.count,
                let edge = row[current, default: nil], graph.destination(of: edge) == current,
                let previous = graph.source(of: edge)
            else { return nil }
            edges.append(edge)
            vertices.append(previous)
            current = previous
        }
        vertices.reverse()
        edges.reverse()
        return Path(source: source, destination: destination, vertices: vertices, edges: edges)
    }
}

extension AllPairsShortestPaths: Sendable where Vertex: Sendable, Edge: Sendable, Weight: Sendable {}

extension AllPairsShortestPaths {
    /// One source's distances and the edges that realize them.
    @usableFromInline
    internal struct Row {
        @usableFromInline var distances: [Vertex: Cost<Weight>]
        @usableFromInline var predecessors: [Vertex: Edge?] = [:]

        @inlinable
        init(source: Vertex, unreachable: [Vertex: Cost<Weight>]) {
            distances = unreachable
            distances[source] = .finite(.zero)
        }

        @inlinable
        mutating func improve(to destination: Vertex, distance: Cost<Weight>, via edge: @autoclosure () -> Edge?) -> Bool {
            guard distance < (distances[destination] ?? .infinite) else { return false }
            distances[destination] = distance
            predecessors[destination] = edge()
            return true
        }
    }

    @inlinable
    internal init(vertices: [Vertex], rowAt: (Int, Vertex) -> Row?) {
        var distances = [Vertex: [Vertex: Cost<Weight>]](minimumCapacity: vertices.count)
        var predecessors = [Vertex: [Vertex: Edge?]](minimumCapacity: vertices.count)
        for (index, source) in vertices.enumerated() {
            guard let row = rowAt(index, source) else { break }
            distances[source] = row.distances
            predecessors[source] = row.predecessors
        }
        self.init(distances: distances, predecessors: predecessors)
    }
}

extension IncidenceGraph where Self: VertexListGraph {
    /// Computes shortest paths between all pairs of vertices using the specified algorithm.
    ///
    /// - Parameter algorithm: The algorithm to use for computing shortest paths.
    /// - Returns: The shortest paths between all pairs of vertices.
    @inlinable
    public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
        using algorithm: some ShortestPathsForAllPairsAlgorithm<Self, Weight>
    ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, Weight> {
        algorithm.shortestPathsForAllPairs(in: self, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds shortest paths between all pairs of vertices using Floyd-Warshall algorithm as the default.
        /// This is efficient for dense graphs and when you need all-pairs shortest paths.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: The shortest paths between all pairs of vertices.
        @inlinable
        public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, Weight> {
            shortestPathsForAllPairs(using: .floydWarshall(weight: weight))
        }
    }
#endif

extension ObservedAlgorithm: ShortestPathsForAllPairsAlgorithm
where Base: ShortestPathsForAllPairsAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Weight = Base.Weight

    @inlinable
    public func shortestPathsForAllPairs(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> AllPairsShortestPaths<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Weight> {
        base.shortestPathsForAllPairs(in: graph, observation: self.observation.followed(by: observation))
    }
}

extension ShortestPathsForAllPairsAlgorithm {
    /// Computes all-pairs shortest paths without observing algorithm events.
    @inlinable
    public func shortestPathsForAllPairs(
        in graph: Graph
    ) -> AllPairsShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
        shortestPathsForAllPairs(in: graph, observation: nil)
    }
}
