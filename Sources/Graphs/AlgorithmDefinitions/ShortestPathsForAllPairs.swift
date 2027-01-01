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
    /// A negative cycle anywhere in the graph invalidates the entire table.
    public let status: ShortestPathStatus

    // Extracted rows share one original listing, including repeated vertices.
    @usableFromInline var listing: [Vertex]?

    /// Creates an empty table with an explicit outcome, including a successful empty graph.
    @inlinable
    public init(status: ShortestPathStatus) {
        self.status = status
        distances = [:]
        predecessors = [:]
    }

    /// Creates a new all-pairs shortest paths result.
    ///
    /// - Parameters:
    ///   - distances: The distances between all pairs of vertices.
    ///   - predecessors: The predecessors for reconstructing paths.
    @inlinable
    public init(distances: [Vertex: [Vertex: Cost<Weight>]], predecessors: [Vertex: [Vertex: Edge?]]) {
        status = .complete
        self.distances = distances
        self.predecessors = predecessors
    }

    /// Creates a complete table whose rows share a single-pass vertex list.
    ///
    /// Pass the original order from `graph.vertices()`, including any duplicates.
    /// Each row extracted with `shortestPaths(from:)` uses that order for
    /// `tree()` and `makePredecessorGraph()` after binding.
    @inlinable
    public init(vertexOrder: [Vertex], distances: [Vertex: [Vertex: Cost<Weight>]], predecessors: [Vertex: [Vertex: Edge?]]) {
        self.init(distances: distances, predecessors: predecessors)
        listing = vertexOrder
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
    public func path(from source: Vertex, to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> GraphPath<Vertex, Edge>? {
        guard !graph.hasRunOut, let costs = distances[source], !graph.hasRunOut,
            case .finite = costs[destination], !graph.hasRunOut
        else { return nil }

        let row = predecessors[source] ?? [:]
        return GraphPath(from: source, to: destination, in: graph, limit: row.count) { row[$0, default: nil] }
    }
}

extension AllPairsShortestPaths: Sendable where Vertex: Sendable, Edge: Sendable, Weight: Sendable {}

extension AllPairsShortestPaths {
    @inlinable
    static var empty: Self { .init(status: .incomplete) }

    /// One source's distances and the edges that realize them.
    @usableFromInline
    internal typealias Row = (distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?])

    @inlinable
    internal init(vertices: [Vertex], listing: [Vertex]? = nil, cancellation: GraphCancellation, rowAt: (Int, Vertex) -> Row?) {
        self = Self.collecting(vertices.enumerated(), minimumCapacity: vertices.count, cancellation: cancellation) { index, source in
            rowAt(index, source).map { (source, $0) }
        }
        if status == .complete { self.listing = listing }
    }

    /// Retain complete rows in source order without requesting a second vertex listing.
    @inlinable
    static func collecting<Inputs: Sequence>(
        _ inputs: Inputs,
        minimumCapacity: Int = 0,
        cancellation: GraphCancellation,
        rowFor: (Inputs.Element) -> (Vertex, Row)?
    ) -> Self {
        var distances = [Vertex: [Vertex: Cost<Weight>]](minimumCapacity: minimumCapacity)
        var predecessors = [Vertex: [Vertex: Edge?]](minimumCapacity: minimumCapacity)
        for input in inputs {
            // A missing row invalidates earlier rows too. Each write can run a vertex's hash or equality.
            guard let (source, row) = rowFor(input), !cancellation.hasRunOut else { return .empty }
            distances[source] = row.distances
            guard !cancellation.hasRunOut else { return .empty }
            predecessors[source] = row.predecessors
            guard !cancellation.hasRunOut else { return .empty }
        }
        // A streaming source iterator can cancel while returning nil.
        guard !cancellation.hasRunOut else { return .empty }
        // A complete search may report only reachable vertices. The saved source
        // keys name all destinations, even when the vertex list was single-pass.
        var vertices: [Vertex] = []
        for index in distances.indices {
            guard !cancellation.hasRunOut else { return .empty }
            guard distances.values[index].count < distances.count else { continue }
            if vertices.isEmpty { vertices = cancellation.collected(distances.keys) }
            for destination in vertices {
                guard !cancellation.hasRunOut else { return .empty }
                if distances.values[index][destination] == nil {
                    guard !cancellation.hasRunOut else { return .empty }
                    distances.values[index][destination] = .infinite
                }
            }
        }
        return cancellation.hasRunOut ? .empty : .init(distances: distances, predecessors: predecessors)
    }
}

extension IncidenceGraph where Self: VertexListGraph {
    /// Builds a shortest-path table with an all-pairs strategy.
    /// The table and its source rows retain this graph. Keep shared topology and weights
    /// stable during lookups. Read the table's unbound data to release the graph.
    /// For a single-source search, use `shortestPathsForAllPairs(repeating: .bfs())` or
    /// adapt it first with `shortestPathsForAllPairs(using: .bfs().allPairs())`.
    /// The Pathfinding trait provides `.johnson(weight:)` and `.floydWarshall(weight:)`.
    @inlinable
    public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
        using algorithm: some ShortestPathsForAllPairsAlgorithm<Self, Weight>
    ) -> BoundAllPairsPaths<Self, Weight> {
        .init(graph: self, table: algorithm.shortestPathsForAllPairs(in: self, observation: nil))
    }

    /// Runs a single-source search from each listed vertex to build one table.
    ///
    /// The table takes O(V²) space. A negative cycle or an interrupted search
    /// invalidates the entire table. For individual row status and predecessors,
    /// use `lazy.shortestPathsForAllPairs(repeating:)`.
    @inlinable
    public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
        repeating strategy: some SingleSourceShortestPathAlgorithm<Self, Weight>
    ) -> BoundAllPairsPaths<Self, Weight> {
        shortestPathsForAllPairs(using: strategy.allPairs())
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Builds a shortest-path table by counting hops from every vertex with BFS.
    ///
    /// Like `repeating: .bfs()`, the table keeps the graph for path lookups.
    /// Edge weights are ignored. Pass `weight:` to minimize a cost instead.
    /// The table takes O(V²) space. Use `lazy.shortestPathsForAllPairs()` to request one
    /// source at a time. An interrupted search invalidates the entire table.
    @inlinable
    public func shortestPathsForAllPairs() -> BoundAllPairsPaths<Self, Int> {
        shortestPathsForAllPairs(repeating: .bfs())
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Builds a shortest-path table using Floyd–Warshall.
        /// This is efficient for dense graphs and when you need all-pairs shortest paths.
        ///
        /// - Parameter weight: The cost definition for edge weights.
        /// - Returns: The shortest paths between all pairs of vertices.
        @inlinable
        public func shortestPathsForAllPairs<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> BoundAllPairsPaths<Self, Weight> {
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
    /// The row shares the table’s saved vertex order, if supplied.
    @inlinable
    public func shortestPaths(from source: Vertex) -> SingleSourceShortestPaths<Vertex, Edge, Weight>? {
        guard let costs = distances[source] else { return nil }
        let row = SingleSourceShortestPaths(source: source, distances: costs, predecessors: predecessors[source] ?? [:], status: .complete)
        return row.savingListing(listing)
    }
}
