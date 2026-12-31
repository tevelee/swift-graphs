/// A strategy that can retain every optimal incoming edge from one source.
/// A goal query may stop after the closest matching distance level.
public protocol SingleSourceAllShortestPathsAlgorithm<Graph, Weight>: AllShortestPathsAlgorithm
where Graph: VertexListGraph, Graph.VertexDescriptor: Hashable {
    /// Saves distances and predecessor edges without enumerating paths.
    func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> ShortestPathsWithAllPredecessors<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>
}

extension SingleSourceAllShortestPathsAlgorithm {
    /// Saves all optimal predecessors using this strategy and its configured observers.
    /// Read the saved row to count or enumerate tied routes without repeating the search.
    @inlinable
    public func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph
    ) -> ShortestPathsWithAllPredecessors<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight> {
        shortestPaths(from: source, in: graph, observation: nil)
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Runs one complete search. Use `recordingAllPredecessors()` to retain ties.
    @inlinable
    public func shortestPaths<W: AdditiveArithmetic & Comparable>(
        from source: VertexDescriptor,
        using algorithm: some SingleSourceAllShortestPathsAlgorithm<Self, W>
    ) -> ShortestPathsWithAllPredecessors<VertexDescriptor, EdgeDescriptor, W> {
        algorithm.shortestPaths(from: source, in: self)
    }
}

extension ObservedAlgorithm: SingleSourceAllShortestPathsAlgorithm where Base: SingleSourceAllShortestPathsAlgorithm {
    /// Forwards observations while collecting labels. Reading the result does not repeat the search.
    @inlinable
    public func shortestPaths(
        from source: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> ShortestPathsWithAllPredecessors<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor, Base.Weight> {
        withObservation(observation) { base, combined in base.shortestPaths(from: source, in: graph, observation: combined) }
    }
}

/// A saved source row with every equally cheap incoming edge. Storage is O(V + E)
/// even when the number of minimum-cost routes is exponential.
///
/// Use the original, unchanged graph to reconstruct routes. Enumeration skips
/// branches whose edges no longer resolve as incoming to the recorded vertex.
/// This check cannot detect changes to costs or establish that a path is still
/// optimal. Repeat the search after editing the graph or its weights.
public struct ShortestPathsWithAllPredecessors<Vertex: Hashable, Edge, Weight: AdditiveArithmetic & Comparable> {
    /// The starting vertex shared by all routes.
    public let source: Vertex
    /// Listed unreachable vertices have infinite distance.
    public let distances: [Vertex: Cost<Weight>]
    /// Optimal incoming edges in discovery order. Parallel edges remain distinct.
    /// The root has no predecessor. Zero-cost ties can form cycles among other vertices.
    public let predecessors: [Vertex: [Edge]]
    /// False if a budget or cancellation interrupted collection. Both maps are then empty.
    public let isComplete: Bool

    // Value storage keeps saved routes sendable without retaining the graph or its iterators.
    @usableFromInline var listing: [Vertex]?
    @usableFromInline var outgoing: [Vertex: [Edge]]?
    @usableFromInline var incoming: [Vertex: [Edge]]?
    // A second search can request the original listing one row at a time.
    @usableFromInline var selectedIncidences: [Vertex: [Edge]]?

    /// Creates a saved result. For each reached non-root vertex, the first incoming
    /// edge must belong to a predecessor tree rooted at the source.
    @inlinable
    public init(source: Vertex, distances: [Vertex: Cost<Weight>], predecessors: [Vertex: [Edge]], isComplete: Bool = true) {
        self.source = source
        self.isComplete = isComplete
        self.distances = isComplete ? distances : [:]
        self.predecessors = isComplete ? predecessors : [:]
    }

    /// Returns nil for a missing label, including an interrupted search.
    @inlinable
    public func distance(to vertex: Vertex) -> Cost<Weight>? { distances[vertex] }

    /// Whether a finite distance was saved. An interrupted search discards all labels,
    /// so this returns false for every vertex in an incomplete result.
    /// - Complexity: One distance lookup without following predecessor edges.
    @inlinable
    public func hasPath(to vertex: Vertex) -> Bool {
        distance(to: vertex)?.finiteValue != nil
    }

    /// One closest matching vertex with a finite distance, or nil if none was recorded.
    /// Ties may resolve in any order. Use `paths(to:in:)` to enumerate routes to that vertex.
    /// - Complexity: One scan of the saved labels, without following predecessors.
    @inlinable
    public func closestVertex(where matches: (Vertex) -> Bool) -> Vertex? {
        distances.closestFiniteMatch(where: matches)?.vertex
    }

    /// The least finite cost of reaching a matching vertex, or nil for an incomplete search or no match.
    /// - Complexity: One scan of the saved labels, without following predecessors.
    @inlinable
    public func shortestDistance(where matches: (Vertex) -> Bool) -> Weight? {
        distances.closestFiniteMatch(where: matches)?.distance
    }

    /// One shortest path to a closest matching vertex in the original, unchanged graph.
    ///
    /// Equal-cost destinations may resolve in any order. As with `path(to:in:)`, the route
    /// follows the first optimal predecessor at each step. An incomplete search, no finite
    /// match or an interrupted lookup on a cancellation-aware graph returns nil.
    /// - Complexity: One scan of the saved labels followed by a walk of just the selected path.
    @inlinable
    public func shortestPath(where matches: (Vertex) -> Bool, in graph: some IncidenceGraph<Vertex, Edge>) -> GraphPath<Vertex, Edge>? {
        let cancellation = GraphCancellation(type(of: graph))
        guard let match = distances.closestFiniteMatch(where: matches, cancellation: cancellation) else { return nil }
        return path(to: match.vertex, in: graph)
    }

    /// Follows the first optimal predecessor at each step in the original, unchanged graph.
    @inlinable public func path(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> GraphPath<Vertex, Edge>? {
        guard !graph.hasRunOut, hasPath(to: destination), !graph.hasRunOut else { return nil }
        return GraphPath(from: source, to: destination, in: graph, limit: predecessors.count) { predecessors[$0]?.first }
    }

    /// Counts the tied, vertex-simple routes to a destination using the saved optimal predecessors.
    ///
    /// Supply the original, unchanged graph to resolve edge endpoints. The count follows
    /// the saved cost rule, even when tied routes have different numbers of edges.
    /// Parallel edges count separately. The empty path at the source counts once.
    ///
    /// - Returns: Zero for a recorded infinite cost. Returns nil for a missing label,
    ///   an incomplete search, an invalid predecessor edge, cancellation on a checked
    ///   graph or a count outside the requested fixed-width integer range.
    /// - Complexity: Expected O(V + E) time over the relevant predecessors when acyclic,
    ///   and O(V) additional space. Zero-cost cycles can require exponential time.
    @inlinable
    public func pathCount<Count: Numeric>(
        to destination: Vertex,
        in graph: some IncidenceGraph<Vertex, Edge>,
        as countType: Count.Type = Int.self
    ) -> Count? {
        let cancellation = GraphCancellation(type(of: graph))
        guard isComplete, !cancellation.hasRunOut, let distance = distances[destination], !cancellation.hasRunOut else { return nil }
        guard case .finite = distance else { return 0 }
        if destination == source { return cancellation.checkedRead(1) }

        func checked<Integer: FixedWidthInteger>(_: Integer.Type) -> Count? {
            let result: Integer? = countPaths(to: destination, in: graph, adding: addingRouteCounts)
            return result as? Count
        }
        if let integer = countType as? any FixedWidthInteger.Type { return checked(integer) }
        return countPaths(to: destination, in: graph) { $0 + $1 }
    }

    /// Enumerates only the requested destination's vertex-simple routes in the original graph.
    /// Parallel edges can give multiple paths with the same vertex sequence.
    /// Cancelling enumeration through a cancellable graph discards the incomplete set.
    @inlinable public func allPaths(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> [GraphPath<Vertex, Edge>] {
        guard !graph.hasRunOut, hasPath(to: destination), !graph.hasRunOut else { return [] }
        let paths = Array(graph.predecessorPaths(from: source, to: destination, predecessors: predecessors))
        return graph.hasRunOut ? [] : paths
    }

    /// Reconstructs one vertex-simple route at a time without repeating the search.
    /// An incomplete search or an unreachable destination yields no routes.
    @inlinable public func paths(to destination: Vertex, in graph: some IncidenceGraph<Vertex, Edge>) -> AnySequence<GraphPath<Vertex, Edge>> {
        guard !graph.hasRunOut, hasPath(to: destination), !graph.hasRunOut else { return AnySequence([]) }
        return AnySequence {
            var paths = graph.predecessorPaths(from: source, to: destination, predecessors: predecessors)
            return AnyIterator { paths.next() }
        }
    }
}

extension ShortestPathsWithAllPredecessors: Sendable where Vertex: Sendable, Edge: Sendable, Weight: Sendable {}
