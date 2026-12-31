/// Runs the supplied strategy once for each listed source, forwarding events in vertex order.
public struct RepeatedSingleSource<Base: SingleSourceShortestPathAlgorithm>: ShortestPathsForAllPairsAlgorithm {
    public typealias Graph = Base.Graph
    public typealias Event = Base.Event
    public typealias Weight = Base.Weight
    @usableFromInline let base: Base

    @inlinable
    init(base: Base) {
        self.base = base
    }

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
        var negativeCycle = false
        var listing: [Graph.VertexDescriptor]? = Graph.self is any RepeatableVertexListing.Type ? nil : []
        var result = AllPairsShortestPaths<Graph.VertexDescriptor, Graph.EdgeDescriptor, Weight>.collecting(
            rows,
            cancellation: GraphCancellation(Graph.self)
        ) { source, row in
            negativeCycle = row.status == .negativeCycle
            guard row.status == .complete else { return nil }
            listing?.append(source)
            return (source, (row.distances, row.predecessors))
        }
        if result.status == .complete { result.listing = listing }
        return negativeCycle ? .init(status: .negativeCycle) : result
    }
}

extension RepeatedSingleSource: Sendable where Base: Sendable {}
extension SingleSourceShortestPathAlgorithm {
    /// Adapts a single-source strategy for APIs that take an all-pairs algorithm.
    /// To build a table directly, call `graph.allPairs.shortestPaths(repeating: strategy)`.
    /// The table stores a distance for every pair of listed vertices, using
    /// `.infinite` for destinations omitted from a complete row. This takes O(V²)
    /// space. Use `allPairs.shortestPathRows(using:)` to read individual rows instead.
    @inlinable
    public func allPairs() -> RepeatedSingleSource<Self> { .init(base: self) }
}
