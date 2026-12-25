/// Runs the supplied strategy once for each listed source, forwarding events in vertex order.
public struct RepeatedSingleSource<Base: SingleSourceShortestPathAlgorithm>: ShortestPathsForAllPairsAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Event = Base.Event
    public typealias Weight = Base.Weight
    @usableFromInline let base: Base

    @inlinable
    init(base: Base) { self.base = base }

    /// A streaming strategy labels only the vertices that it reaches.
    @usableFromInline var omitsUnreachable: Bool { base is any StreamingRowStrategy }

    /// Retains every distance and predecessor row. An incomplete row or negative cycle invalidates the entire table.
    @inlinable
    public func shortestPathsForAllPairs(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    )
        -> AllPairsShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>
    {
        // Consume a source only when its search can start. If the iterator cancels
        // at its end, observers still see all preceding searches in source order.
        let rows = RowSources(graph, using: base, sparse: true) { strategy, source in
            (source, strategy.shortestPaths(from: source, in: graph, observation: observation))
        }
        return .collecting(rows, fillUnreachable: omitsUnreachable, cancellation: GraphCancellation(Graph.self)) { source, row in
            guard row.isComplete, !row.hasNegativeCycle else { return nil }
            return (source, (row.distances, row.predecessors))
        }
    }
}

extension RepeatedSingleSource: Sendable where Base: Sendable {}
extension SingleSourceShortestPathAlgorithm {
    /// Adapts a strategy for `shortestPathsForAllPairs(using:)`. Storage can grow quadratically.
    @inlinable
    public func allPairs() -> RepeatedSingleSource<Self> { .init(base: self) }
}
