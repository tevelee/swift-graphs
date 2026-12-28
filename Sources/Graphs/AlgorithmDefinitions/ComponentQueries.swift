/// Finds weak or strong components of a graph.
///
/// Selecting the query reads no graph data. Each operation runs independently.
/// Keep the result of `strong()` to inspect membership and build a condensation
/// from the same partition.
public struct ComponentQueries<Base: IncidenceGraph> {
    @usableFromInline let graph: Base

    @inlinable
    init(_ graph: Base) { self.graph = graph }
}

extension ComponentQueries: Sendable where Base: Sendable {}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Finds connected components. Use `weak()` to ignore edge direction
    /// or `strong()` to require paths in both directions.
    @inlinable public var components: ComponentQueries<Self> { .init(self) }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension BidirectionalGraph where Self: VertexListGraph {
        /// Labels weak components in a caller-supplied map, even for vertices without hashing.
        @inlinable public var components: ComponentQueries<Self> { .init(self) }
    }
#endif
