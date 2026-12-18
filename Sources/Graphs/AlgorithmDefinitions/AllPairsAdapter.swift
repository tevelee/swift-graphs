/// Runs the supplied strategy once for each listed source, forwarding events in vertex order.
public struct RepeatedSingleSource<Base: SingleSourceShortestPathAlgorithm>: ShortestPathsForAllPairsAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Event = Base.Event
    public typealias Weight = Base.Weight
    fileprivate let base: Base

    /// Retains every distance and predecessor row. An incomplete row or negative cycle invalidates the entire table.
    public func shortestPathsForAllPairs(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    )
        -> AllPairsShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>
    {
        var distances: [Graph.VertexDescriptor: [Graph.VertexDescriptor: Cost<Weight>]] = [:]
        var predecessors: [Graph.VertexDescriptor: [Graph.VertexDescriptor: Graph.EdgeDescriptor?]] = [:]
        let rows = RowSources(graph, using: base) { strategy, source in
            (source, strategy.shortestPaths(from: source, in: graph, observation: observation))
        }
        for (source, row) in rows {
            guard row.isComplete, !row.hasNegativeCycle, !graph.hasRunOut else { return .empty }
            distances[source] = row.distances
            predecessors[source] = row.predecessors
        }
        guard !graph.hasRunOut else { return .empty }
        return .init(distances: distances, predecessors: predecessors)
    }
}
extension SingleSourceShortestPathAlgorithm {
    /// Adapts a strategy for `shortestPathsForAllPairs(using:)`. Storage can grow quadratically.
    public func allPairs() -> RepeatedSingleSource<Self> { .init(base: self) }
}
