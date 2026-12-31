/// Shortest paths from every listed source, as a table or a stream of rows.
///
/// Selecting the query reads no graph data. Each operation runs independently.
/// Use `distanceRows(using:)` to read costs one source at a time or
/// `shortestPathRows(using:)` to keep the predecessors for each source.
public struct AllPairsQueries<Base: IncidenceGraph & VertexListGraph> where Base.VertexDescriptor: Hashable {
    @usableFromInline let graph: Base

    @inlinable
    init(_ graph: Base) { self.graph = graph }
}

extension AllPairsQueries: Sendable where Base: Sendable {}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Finds shortest paths for all pairs. Choose a complete table or stream rows on demand.
    @inlinable public var allPairs: AllPairsQueries<Self> { .init(self) }
}
