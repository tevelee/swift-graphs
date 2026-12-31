/// Finds weak or strong components of a graph.
///
/// Selecting the query reads no graph data. Each operation runs independently.
/// Keep the result of `strong()` to inspect membership and build a condensation
/// from the same partition.
public struct ComponentQueries<Base: IncidenceGraph> {
    @usableFromInline let graph: Base

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        // The graph supplies either incoming rows or hashable vertices. Record
        // that choice without capturing the graph a second time.
        @usableFromInline let labeling: any WeakComponentLabeling<Base>.Type

        @inlinable
        init(_ graph: Base, labeling: any WeakComponentLabeling<Base>.Type) {
            self.graph = graph
            self.labeling = labeling
        }
    #else
        @inlinable
        init(_ graph: Base) { self.graph = graph }
    #endif
}

extension ComponentQueries: Sendable where Base: Sendable {}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Finds connected components. Use `weak()` to ignore edge direction
    /// or `strong()` to require paths in both directions.
    @inlinable public var components: ComponentQueries<Self> {
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            .init(self, labeling: OutgoingWeakLabels<Self>.self)
        #else
            .init(self)
        #endif
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension BidirectionalGraph where Self: VertexListGraph {
        /// Labels weak components in a caller-supplied map, even for vertices without hashing.
        @inlinable public var components: ComponentQueries<Self> {
            .init(self, labeling: BidirectionalWeakLabels<Self>.self)
        }
    }
#endif
