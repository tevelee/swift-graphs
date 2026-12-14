extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Runs one distance query per requested source, in vertex order. Each dictionary
    /// is independent. A strategy that omits unreachable vertices also omits them here.
    @inlinable public func distanceRows<D>(
        using strategy: some ShortestDistancesAlgorithm<Self, D>
    ) -> some Sequence<(source: VertexDescriptor, distances: [VertexDescriptor: D])> {
        AnySequence {
            self.vertices().lazy.map { source in
                (source: source, distances: self.shortestDistances(from: source, using: strategy))
            }.makeIterator()
        }
    }

    /// Runs a single-source strategy on demand for each listed vertex, in order.
    /// Inspect each row's hasNegativeCycle before using its distances. Use allPairs()
    /// instead when you need one table validated across all sources.
    @inlinable public func shortestPathRows<W: AdditiveArithmetic & Comparable>(
        using strategy: some SingleSourceShortestPathAlgorithm<Self, W>
    ) -> some Sequence<SingleSourceShortestPaths<VertexDescriptor, EdgeDescriptor, W>> {
        AnySequence {
            self.vertices().lazy.map { self.shortestPaths(from: $0, using: strategy) }.makeIterator()
        }
    }
}
