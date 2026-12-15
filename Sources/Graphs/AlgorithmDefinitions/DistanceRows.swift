extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Runs one distance query per requested source, in vertex order. Each dictionary
    /// is independent and can contain a partial result when a search has a work limit.
    /// Use `shortestPathRows(using:)` to check completion for each source.
    @inlinable public func distanceRows<D>(
        using strategy: some ShortestDistancesAlgorithm<Self, D>
    ) -> some Sequence<(source: VertexDescriptor, distances: [VertexDescriptor: D])> {
        RowSources(self).lazy.map { source in
            (source: source, distances: self.shortestDistances(from: source, using: strategy))
        }
    }

    /// Runs a single-source strategy on demand for each listed vertex, in order.
    /// Check `isComplete` and `hasNegativeCycle` before interpreting missing routes. Use allPairs()
    /// instead when you need one table validated across all sources.
    @inlinable public func shortestPathRows<W: AdditiveArithmetic & Comparable>(
        using strategy: some SingleSourceShortestPathAlgorithm<Self, W>
    ) -> some Sequence<SingleSourceShortestPaths<VertexDescriptor, EdgeDescriptor, W>> {
        RowSources(self).lazy.map { self.shortestPaths(from: $0, using: strategy) }
    }
}
