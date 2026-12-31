/// Distances recorded by one source search, without predecessor storage.
public struct DistanceRow<Vertex: Hashable, Distance> {
    /// The vertex that started the search.
    public let source: Vertex
    /// Settled labels, including those available when a work budget stopped the search.
    public let distances: [Vertex: Distance]
    /// Whether the strategy finished with a valid row for analysis.
    /// A missing entry in an incomplete row can still be reachable. For a strategy that
    /// detects negative cycles, use `shortestPathRows(using:)` and inspect each row’s
    /// `status` when you need to distinguish a negative cycle from an interruption.
    public let isComplete: Bool

    /// Records a source, its labels and the strategy’s completion report.
    @inlinable
    public init(source: Vertex, distances: [Vertex: Distance], isComplete: Bool) {
        self.source = source
        self.distances = distances
        self.isComplete = isComplete
    }
}

extension DistanceRow: PropertyMap {
    /// Reads the saved distance to a destination without advancing the row iterator.
    /// A missing label returns nil. Check `isComplete` before treating a listed
    /// vertex with no label as unreachable.
    /// - Complexity: Expected O(1).
    @inlinable
    public subscript(destination: Vertex) -> Distance? { distances[destination] }
}

extension DistanceRow where Distance: Comparable {
    /// Returns a matching vertex with the least recorded distance, or nil if no recorded vertex matches.
    /// Any tied vertex can win. On an incomplete row, an unrecorded vertex may be closer.
    /// - Complexity: O(n) for n recorded labels, with constant extra space.
    @inlinable
    public func closestVertex(where matches: (Vertex) -> Bool) -> Vertex? {
        distances.closestMatch(where: matches, distance: { $0 })?.vertex
    }

    /// Returns the least recorded distance to a matching vertex, or nil if no recorded vertex matches.
    /// On an incomplete row, an unrecorded vertex may be closer.
    /// - Complexity: O(n) for n recorded labels, with constant extra space.
    @inlinable
    public func shortestDistance(where matches: (Vertex) -> Bool) -> Distance? {
        distances.closestMatch(where: matches, distance: { $0 })?.distance
    }
}

extension DistanceRow: Sendable where Vertex: Sendable, Distance: Sendable {}
extension DistanceRow: Equatable where Distance: Equatable {}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Yields hop counts for reachable vertices, running BFS once per requested source.
    ///
    /// Rows follow vertex order and omit unreachable destinations. To keep
    /// predecessors as well, use `shortestPathRows()`.
    @inlinable public func shortestDistanceRows() -> some Sequence<DistanceRow<VertexDescriptor, Int>> {
        shortestDistanceRows(using: .bfs())
    }

    /// Runs one distance query per requested source, in vertex order. Each dictionary
    /// is independent and can contain a partial result when a search has a work limit.
    /// Check `row.isComplete` before treating missing entries as unreachable.
    /// BFS, Dijkstra, uniform-cost search, Dial, 0–1 BFS and DAG distances retain
    /// single-pass outgoing rows for later sources in the same iterator.
    /// Keep the graph stable during iteration. Retaining those edges takes up to O(V + E) space.
    /// Each iterator opens its vertex list on the first request. Inside `withTaskCancellation`,
    /// cancellation ends iteration and discards the row in progress.
    @inlinable public func shortestDistanceRows<D>(
        using strategy: some ShortestDistancesAlgorithm<Self, D>
    ) -> some Sequence<DistanceRow<VertexDescriptor, D>> {
        RowSources(self, using: strategy, sparse: true) { strategy, source in
            var map = SparsePropertyMap<VertexDescriptor, D>()
            let complete = self.shortestDistances(from: source, storingIn: &map, using: strategy)
            return DistanceRow(source: source, distances: map.values, isComplete: complete)
        }
    }

    /// Yields a breadth-first predecessor tree and hop counts for each requested source.
    ///
    /// Rows follow vertex order. To retain the entire table, use `shortestPathsForAllPairs()`.
    @inlinable public func shortestPathRows() -> some Sequence<SingleSourceShortestPaths<VertexDescriptor, EdgeDescriptor, Int>> {
        shortestPathRows(using: .bfs())
    }

    /// Runs a single-source strategy on demand for each listed vertex, in order.
    /// Check `row.status` before interpreting missing routes. A search can finish with
    /// `isComplete == true` and `status == .negativeCycle`. Later sources can still yield
    /// valid paths. Use `allPairs()` when you need one table validated across all sources.
    /// BFS, Dijkstra, uniform-cost search, Dial and 0–1 BFS retain single-pass outgoing
    /// rows for later sources in the same iterator.
    /// Keep the graph stable during iteration. Retaining those edges takes up to O(V + E) space.
    /// Each iterator opens its vertex list on the first request. Inside `withTaskCancellation`,
    /// cancellation ends iteration and discards the row in progress.
    @inlinable public func shortestPathRows<W: AdditiveArithmetic & Comparable>(
        using strategy: some SingleSourceShortestPathAlgorithm<Self, W>
    ) -> some Sequence<SingleSourceShortestPaths<VertexDescriptor, EdgeDescriptor, W>> {
        RowSources(self, using: strategy) { self.shortestPaths(from: $1, using: $0) }
    }
}
