/// Searches and sufficient conditions for routes that visit every vertex exactly once.
///
/// Use `path()` or `cycle()` to recover a route. On a bidirectional graph,
/// `hasPath()` and `hasCycle()` can answer the question without constructing
/// a route. Each call starts a separate query on the supplied graph.
public struct HamiltonianQueries<Base: IncidenceGraph> where Base.VertexDescriptor: Hashable {
    @usableFromInline let graph: Base

    @inlinable
    init(_ graph: Base) { self.graph = graph }
}

extension HamiltonianQueries: Sendable where Base: Sendable {}

#if GRAPHS_USES_TRAITS && !GRAPHS_ADVANCED
    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
#endif
extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Finds paths and cycles that visit every vertex exactly once.
    /// Accessing this property reads no vertices or edges.
    @inlinable
    public var hamiltonian: HamiltonianQueries<Self> { .init(self) }
}

#if GRAPHS_USES_TRAITS && !GRAPHS_ADVANCED
    @available(*, unavailable, message: "Enable the \"Advanced\" trait of swift-graphs in Package.swift.")
#endif
extension BidirectionalGraph where VertexDescriptor: Hashable {
    /// Tests Hamiltonian conditions. A vertex list also enables path and cycle searches.
    /// Accessing this property reads no vertices or edges.
    @inlinable
    public var hamiltonian: HamiltonianQueries<Self> { .init(self) }
}
