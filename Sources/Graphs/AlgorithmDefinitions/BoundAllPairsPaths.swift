/// A saved shortest-path table paired with the original graph.
/// Extracting a row shares its storage and keeps that graph for route reconstruction.
/// Keep the graph and its costs stable while using the table or any extracted rows.
public struct BoundAllPairsPaths<Base: IncidenceGraph, Weight: AdditiveArithmetic & Comparable>
where Base.VertexDescriptor: Hashable {
    @usableFromInline let graph: Base

    /// The original table without the graph. Reading it shares the saved storage.
    public let unbound: AllPairsShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Weight>

    /// Creates a result from a manually constructed table and its original graph.
    /// Graph queries already return this type.
    @inlinable
    public init(graph: Base, table: AllPairsShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Weight>) {
        self.graph = graph
        unbound = table
    }

    /// Saved costs by source and destination, including infinite costs for unreachable pairs.
    @inlinable public var distances: [Base.VertexDescriptor: [Base.VertexDescriptor: Cost<Weight>]] { unbound.distances }

    /// The original predecessor edges for each source and destination.
    @inlinable public var predecessors: [Base.VertexDescriptor: [Base.VertexDescriptor: Base.EdgeDescriptor?]] { unbound.predecessors }

    /// The outcome for the whole graph. A negative cycle anywhere invalidates the table.
    @inlinable public var status: ShortestPathStatus { unbound.status }

    /// Reads a saved cost in expected O(1) time. Unreachable pairs have infinite cost.
    /// Missing entries and interrupted lookups return nil.
    @inlinable
    public func distance(from source: Base.VertexDescriptor, to destination: Base.VertexDescriptor) -> Cost<Weight>? {
        graph.indexedValue(unbound.distance(from: source, to: destination), or: nil)
    }

    /// Whether a finite cost is available for this pair. An interrupted lookup returns false.
    @inlinable
    public func hasPath(from source: Base.VertexDescriptor, to destination: Base.VertexDescriptor) -> Bool {
        distance(from: source, to: destination)?.finiteValue != nil
    }

    /// Follows the saved predecessor edges in the bound graph without running another search.
    @inlinable
    public func path(
        from source: Base.VertexDescriptor,
        to destination: Base.VertexDescriptor
    ) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        unbound.path(from: source, to: destination, in: graph)
    }

    /// Selects one source in expected O(1) time. The row preserves the table's
    /// vertex order, if supplied. Missing rows and interrupted reads return nil.
    @inlinable
    public func shortestPaths(from source: Base.VertexDescriptor) -> BoundPaths<Base, Weight>? {
        graph.indexedValue(unbound.shortestPaths(from: source), or: nil).map { BoundPaths(graph: graph, paths: $0) }
    }

    /// Computes outgoing eccentricities from saved distances in O(V²) expected time.
    /// Returns an incomplete result for invalid tables or interrupted reads.
    @inlinable
    public func eccentricities() -> Eccentricities<Base.VertexDescriptor, Weight> {
        unbound.eccentricities(cancellation: GraphCancellation(Base.self))
    }
}

extension BoundAllPairsPaths: Sendable
where Base: Sendable, Base.VertexDescriptor: Sendable, Base.EdgeDescriptor: Sendable, Weight: Sendable {}

extension BoundAllPairsPaths: CustomStringConvertible {
    /// A summary of the saved table without reading the graph.
    public var description: String { unbound.description }
}
