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
/// When a built-in all-pairs search is cancelled, both tables are empty.
/// A missing entry is different from a completed search reporting an unreachable pair.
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
        guard !graph.hasRunOut, let costs = distances[source], !graph.hasRunOut,
            case .finite = costs[destination], !graph.hasRunOut
        else { return nil }

        let row = predecessors[source] ?? [:]
        return Path(from: source, to: destination, in: graph, limit: row.count) { row[$0, default: nil] }
    }
}

extension AllPairsShortestPaths: Sendable where Vertex: Sendable, Edge: Sendable, Weight: Sendable {}

extension AllPairsShortestPaths {
    @inlinable
    static var empty: Self { .init(distances: [:], predecessors: [:]) }

    /// One source's distances and the edges that realize them.
    @usableFromInline
    internal typealias Row = (distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?])

    @inlinable
    internal init(vertices: [Vertex], cancellation: GraphCancellation, rowAt: (Int, Vertex) -> Row?) {
        var distances = [Vertex: [Vertex: Cost<Weight>]](minimumCapacity: vertices.count)
        var predecessors = [Vertex: [Vertex: Edge?]](minimumCapacity: vertices.count)
        for (index, source) in vertices.enumerated() {
            // The public result has no partial-table state. A missing row invalidates earlier rows too.
            guard let row = rowAt(index, source), !cancellation.hasRunOut else {
                self = .empty
                return
            }
            // Either dictionary write can cancel through the source's hash or equality.
            distances[source] = row.distances
            guard !cancellation.hasRunOut else {
                self = .empty
                return
            }
            predecessors[source] = row.predecessors
            guard !cancellation.hasRunOut else {
                self = .empty
                return
            }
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
        shortestPathsForAllPairs(using: algorithm, observation: nil)
    }

    @inlinable
    func shortestPathsForAllPairs<Algorithm: ShortestPathsForAllPairsAlgorithm>(
        using algorithm: Algorithm,
        observation: AlgorithmObservation<Algorithm.Event>?
    ) -> AllPairsShortestPaths<VertexDescriptor, EdgeDescriptor, Algorithm.Weight> where Algorithm.Graph == Self {
        algorithm.shortestPathsForAllPairs(in: self, observation: observation)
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
    // swift-format-ignore
    #if compiler(>=6.2) && compiler(<6.3)
        // Swift 6.2 needs a distinct witness name to reconstruct observed results in debug builds.
        @_spi(Swift62)
        @_implements(ShortestPathsForAllPairsAlgorithm, Weight)
        public typealias AllPairsWeight = Base.Weight
    #endif
    public typealias Graph = Base.Graph
    public typealias Weight = Base.Weight

    @inlinable
    public func shortestPathsForAllPairs(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> AllPairsShortestPaths<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Weight> {
        withObservation(observation) { base, combined in base.shortestPathsForAllPairs(in: graph, observation: combined) }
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

extension AllPairsShortestPaths {
    /// Reuses a saved source row, including its predecessor edges. Missing rows return nil.
    public func shortestPaths(from source: Vertex) -> SingleSourceShortestPaths<Vertex, Edge, Weight>? {
        guard let costs = distances[source] else { return nil }
        return .init(source: source, distances: costs, predecessors: predecessors[source] ?? [:], hasNegativeCycle: false)
    }
}
