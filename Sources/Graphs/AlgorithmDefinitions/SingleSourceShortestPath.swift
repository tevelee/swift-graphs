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

/// The outcome of a saved shortest-path search.
public enum ShortestPathStatus: Hashable, Sendable {
    /// The search finished under its traversal rules.
    case complete
    /// The search stopped early. A saved single-source row can still contain settled distances.
    case incomplete
    /// A negative cycle invalidated the result.
    case negativeCycle
}

/// A result containing shortest paths from a single source vertex.
public struct SingleSourceShortestPaths<Vertex: Hashable, Edge, Weight: AdditiveArithmetic & Comparable> {
    /// The source of this search, if supplied when the result was constructed.
    public let source: Vertex?
    /// Whether the search finished under its traversal rules without interruption.
    /// Use `status == .complete` to require a valid row. A search can finish
    /// by detecting a negative cycle, in which case this flag is still true.
    public let isComplete: Bool
    /// On incomplete rows, a finite cost is final and `.infinite` means no settled distance was recorded.
    public let distances: [Vertex: Cost<Weight>]
    /// The predecessor edges for reconstructing paths.
    public let predecessors: [Vertex: Edge?]
    /// Whether a negative cycle was detected.
    public let hasNegativeCycle: Bool

    // A one-shot listing cannot be recovered from the keys of either table.
    @usableFromInline var listing: [Vertex]?

    @inlinable
    func savingListing(_ vertices: [Vertex]?) -> Self {
        var copy = self
        if status == .complete { copy.listing = vertices }
        return copy
    }

    /// The outcome to check before using this row or interpreting a missing route.
    /// A reachable negative cycle takes precedence over completion. An incomplete
    /// row can still supply settled distances, but cannot prove unreachability.
    @inlinable
    public var status: ShortestPathStatus {
        if hasNegativeCycle { return .negativeCycle }
        return isComplete ? .complete : .incomplete
    }

    /// Records a search outcome and its labels, optionally remembering the source.
    ///
    /// Use `.complete` for a valid row, `.incomplete` to retain settled labels after
    /// an interruption, or `.negativeCycle` when the search finished by detecting
    /// a reachable negative cycle. In the last case the raw dictionaries are
    /// preserved for inspection, but route and distance queries return nil.
    @inlinable
    public init(source: Vertex? = nil, distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?], status: ShortestPathStatus) {
        self.init(
            source: source,
            distances: distances,
            predecessors: predecessors,
            hasNegativeCycle: status == .negativeCycle,
            isComplete: status != .incomplete
        )
    }

    /// Creates a result from separate cycle and completion flags.
    /// Prefer `init(source:distances:predecessors:status:)` when reporting one outcome.
    ///
    /// - Parameters:
    ///   - distances: The distances from the source to each vertex.
    ///   - predecessors: The predecessor edges for reconstructing paths.
    ///   - hasNegativeCycle: Whether a negative cycle was detected.
    ///   - isComplete: Whether the search finished without interruption.
    @inlinable
    public init(distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?], hasNegativeCycle: Bool, isComplete: Bool = true) {
        self.init(source: nil, distances: distances, predecessors: predecessors, hasNegativeCycle: hasNegativeCycle, isComplete: isComplete)
    }

    /// Records the source and separate cycle and completion flags. When both
    /// conditions apply, `status` reports the negative cycle and `isComplete`
    /// retains the caller's independent completion flag.
    @inlinable
    public init(source: Vertex?, distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?], hasNegativeCycle: Bool, isComplete: Bool = true) {
        self.source = source
        self.distances = distances
        self.predecessors = predecessors
        self.hasNegativeCycle = hasNegativeCycle
        self.isComplete = isComplete
    }

    /// Creates a complete result that can reuse a single-pass vertex list.
    ///
    /// Pass the original order from `graph.vertices()`, including any duplicates.
    /// After binding, `tree()` and `makePredecessorGraph()` use this order to
    /// check reachable vertices without requesting the list again.
    @inlinable
    public init(source: Vertex, vertexOrder: [Vertex], distances: [Vertex: Cost<Weight>], predecessors: [Vertex: Edge?]) {
        self.init(source: source, distances: distances, predecessors: predecessors, status: .complete)
        listing = vertexOrder
    }

    /// Gets the distance from the source to a vertex.
    ///
    /// - Parameter vertex: The destination vertex.
    /// - Returns: The recorded cost, or `nil` for a missing vertex or a negative cycle. On an incomplete row,
    ///   `.infinite` means the vertex has no settled distance and may still be reachable.
    @inlinable
    public func distance(to vertex: Vertex) -> Cost<Weight>? {
        hasNegativeCycle ? nil : distances[vertex]
    }

    /// Whether a valid finite distance was saved, even if the row has no saved source.
    /// On an incomplete row, false can also mean the search stopped before settling the vertex.
    /// - Complexity: One distance lookup without following predecessor edges.
    @inlinable
    public func hasPath(to vertex: Vertex) -> Bool {
        distance(to: vertex)?.finiteValue != nil
    }

    /// Reconstructs a path from the saved source using the original graph and its edge descriptors.
    /// Returns nil for an unreachable destination, a negative cycle, or a result created without a source.
    @inlinable
    public func path(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> GraphPath<Vertex, Edge>? {
        guard let source else { return nil }
        return path(from: source, to: destination, in: graph)
    }

    @inlinable
    func rooted(at source: Vertex) -> Self {
        Self(source: source, distances: distances, predecessors: predecessors, hasNegativeCycle: hasNegativeCycle, isComplete: isComplete).savingListing(
            listing
        )
    }

    /// Gets the shortest path from the source to a destination vertex.
    ///
    /// - Parameters:
    ///   - source: The source used for the search. If the result has a saved source, these must match.
    ///   - destination: The destination vertex.
    ///   - graph: The graph to reconstruct the path in.
    /// - Returns: The shortest path, or `nil` if no path exists or a negative cycle was detected.
    @inlinable
    public func path(from source: Vertex, to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> GraphPath<Vertex, Edge>? {
        guard !hasNegativeCycle, !graph.hasRunOut else { return nil }
        if let savedSource = self.source, savedSource != source { return nil }
        guard !graph.hasRunOut, case .finite = distances[destination] else { return nil }

        return GraphPath(from: source, to: destination, in: graph, limit: predecessors.count) { predecessors[$0, default: nil] }
    }
}

extension SingleSourceShortestPaths: Sendable where Vertex: Sendable, Edge: Sendable, Weight: Sendable {}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    // A stored-weight factory can start either strategy chain. Give completion one
    // context for the next modifier, keeping both choices of result type available.
    /// Saves distances and predecessor edges for repeated route queries from one source.
    /// Check `isComplete` before treating an infinite distance as evidence of disconnection.
    ///
    /// If a custom strategy can also save every optimal predecessor, specify
    /// ``BoundPaths`` to keep one edge per reached vertex.
    /// Without a result type, Swift selects ``BoundPathsWithAllPredecessors``.
    ///
    /// The result retains this graph for route and tree queries. Keep shared storage and
    /// weights stable. Read `unbound` to keep just the saved data.
    /// Built-in strategies can keep O(V) vertex descriptors for `tree()`
    /// and `makePredecessorGraph()` when the listing may be single-pass.
    ///
    /// Use `shortestDistances(from:using:)` for costs alone. If only a few destinations
    /// are requested, `search(from:using:).settledPaths()` advances BFS, Dijkstra or uniform-cost on demand.
    ///
    /// - Parameters:
    ///   - source: The source vertex to compute shortest paths from.
    ///   - algorithm: The algorithm to use for computing shortest paths.
    /// - Returns: The shortest paths from the source to all reachable vertices.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    @_disfavoredOverload
    public func shortestPaths<Weight: AdditiveArithmetic & Comparable>(
        from source: VertexDescriptor,
        using algorithm: some SingleSourceShortestPathAlgorithm<Self, Weight>
    ) -> BoundPaths<Self, Weight> {
        .init(graph: self, paths: algorithm.shortestPaths(from: source, in: self))
    }

    /// Saves the routes with the fewest edges from one source, for repeated queries.
    ///
    /// Each edge counts as one step, even if it carries a weight. Pass `weight:` to minimize a cost instead.
    /// Use `shortestDistances(from:)` for the numbers of edges alone.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPaths(from source: VertexDescriptor) -> BoundPaths<Self, Int> {
        shortestPaths(from: source, using: .bfs())
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        /// Saves the cheapest routes from one source using Dijkstra, for repeated queries.
        ///
        /// Mark weights of a signed type with ``CostDefinition/nonnegative(_:)``. For negative weights, pass a strategy such as
        /// `.bellmanFord(weight:)` to `shortestPaths(from:using:)`.
        #if compiler(>=6.3)
            @export(implementation)
        #else
            @inlinable
        #endif
        public func shortestPaths<Weight: NonnegativeWeight>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> BoundPaths<Self, Weight.Distance> {
            shortestPaths(from: source, using: .dijkstra(weight: weight))
        }
    #endif
}

extension ObservedAlgorithm: SingleSourceShortestPathAlgorithm
where Base: SingleSourceShortestPathAlgorithm {
    @inlinable
    public func shortestPaths(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> SingleSourceShortestPaths<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Weight> {
        withObservation(observation) { base, combined in
            base.shortestPaths(from: source, in: graph, observation: combined).rooted(at: source)
        }
    }
}

extension SingleSourceShortestPathAlgorithm {
    /// Computes single-source shortest paths without observing algorithm events.
    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    public func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph
    ) -> SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
        shortestPaths(from: source, in: graph, observation: nil).rooted(at: source)
    }

    // A row-based strategy must finish the search and compare every finite
    // candidate before it can claim a closest goal.
    @inlinable
    func closestGoal(
        from source: Graph.VertexDescriptor,
        until matches: (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> (
        row: SingleSourceShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>,
        vertex: Graph.VertexDescriptor,
        distance: Weight
    )? {
        let cancellation = GraphCancellation(Graph.self)
        guard !cancellation.hasRunOut else { return nil }
        let row = shortestPaths(from: source, in: graph, observation: observation)
        guard row.isComplete, let match = row.closestMatch(where: matches, cancellation: cancellation) else { return nil }
        return (row, match.vertex, match.distance)
    }
}

extension SingleSourceShortestPaths {
    /// One closest finite match among the recorded labels. Equal-cost matches may be returned in any order.
    /// On an incomplete row, an unrecorded vertex may be closer.
    /// A reachable negative cycle invalidates all labels.
    @inlinable
    public func closestVertex(where matches: (Vertex) -> Bool) -> Vertex? {
        closestMatch(where: matches)?.vertex
    }

    // Inline the scan so direct saved-row reads can drop cancellation checks.
    @inline(__always)
    @inlinable
    func closestMatch(
        where matches: (Vertex) -> Bool,
        cancellation: GraphCancellation? = nil
    ) -> (vertex: Vertex, distance: Weight)? {
        guard !hasNegativeCycle else { return nil }
        return distances.closestFiniteMatch(where: matches, cancellation: cancellation)
    }

    /// The least finite cost of reaching a matching vertex, if there is one.
    @inlinable
    public func shortestDistance(where matches: (Vertex) -> Bool) -> Weight? {
        closestMatch(where: matches)?.distance
    }

    /// Reconstructs only the winning path from this saved source.
    @inlinable
    public func shortestPath(where matches: (Vertex) -> Bool, in graph: some IncidenceGraph<Vertex, Edge>) -> GraphPath<Vertex, Edge>? {
        let cancellation = GraphCancellation(type(of: graph))
        guard let match = closestMatch(where: matches, cancellation: cancellation) else { return nil }
        return path(to: match.vertex, in: graph)
    }
}

extension Dictionary {
    // Goal selection depends only on the saved costs, regardless of how many predecessors were kept.
    @inline(__always)
    @inlinable
    func closestFiniteMatch<Weight: Comparable>(
        where matches: (Key) -> Bool,
        cancellation: GraphCancellation? = nil
    ) -> (vertex: Key, distance: Weight)? where Value == Cost<Weight> {
        closestMatch(where: matches, distance: { $0.finiteValue }, cancellation: cancellation)
    }

    @inline(__always)
    @inlinable
    func closestMatch<Distance: Comparable>(
        where matches: (Key) -> Bool,
        distance project: (Value) -> Distance?,
        cancellation: GraphCancellation? = nil
    ) -> (vertex: Key, distance: Distance)? {
        var best: (vertex: Key, distance: Distance)?
        for (vertex, cost) in self {
            if cancellation?.hasRunOut == true { return nil }
            guard let distance = project(cost), matches(vertex) else { continue }
            if cancellation?.hasRunOut == true { return nil }
            if let best, best.distance <= distance { continue }
            best = (vertex, distance)
        }
        return cancellation?.hasRunOut == true ? nil : best
    }
}
