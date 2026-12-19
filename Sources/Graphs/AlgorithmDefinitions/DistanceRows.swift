extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Runs one distance query per requested source, in vertex order. Each dictionary
    /// is independent and can contain a partial result when a search has a work limit.
    /// Use `shortestPathRows(using:)` to check completion for each source.
    /// BFS, Dijkstra, uniform-cost search, Dial, 0–1 BFS and DAG distances retain
    /// single-pass outgoing rows for later sources in the same iterator.
    /// Keep the graph stable during iteration. Retaining those edges takes up to O(V + E) space.
    /// Each iterator opens its vertex list on the first request. Inside `withTaskCancellation`,
    /// cancellation ends iteration and discards the row in progress.
    @inlinable public func distanceRows<D>(
        using strategy: some ShortestDistancesAlgorithm<Self, D>
    ) -> some Sequence<(source: VertexDescriptor, distances: [VertexDescriptor: D])> {
        RowSources(self, using: strategy, sparse: true) { strategy, source in
            (source: source, distances: self.shortestDistances(from: source, using: strategy))
        }
    }

    /// Runs a single-source strategy on demand for each listed vertex, in order.
    /// Check `isComplete` and `hasNegativeCycle` before interpreting missing routes. Use allPairs()
    /// instead when you need one table validated across all sources.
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
