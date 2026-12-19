import OrderedCollections

extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
    /// Retains selected edges on the original vertex set, including isolates.
    ///
    /// Supply descriptors from this graph. Selection tests descriptor equality,
    /// so all occurrences of an indistinguishable descriptor survive together.
    /// On a symmetric undirected graph either incidence selects both, including
    /// both ends of a loop. On an asymmetric view each orientation is directed.
    /// Use `induced(byEdges:)` to restrict the vertices to the endpoints instead.
    ///
    /// - Complexity: Expected O(k) time and space for k supplied edges on directed
    ///   graphs and plain undirected views. Other undirected views can also
    ///   require a symmetry check and a scan of selected destinations' rows.
    @inlinable
    public func retainingEdges(_ edges: some Sequence<EdgeDescriptor>) -> SelectedEdges<Self> {
        let cancellation = GraphCancellation(Self.self)
        let members = membershipDescriptors(for: cancellation.collected(edges))
        let selection = cancellation.enabled ? Set(cancellation.elements(members)) : Set(members)
        // Hashing a descriptor can cancel even on the last insertion.
        guard !cancellation.hasRunOut else { return SelectedEdges(filterEdges { _ in false }) }
        return SelectedEdges(filterEdges(where: selection.contains))
    }

    /// The edge-induced subgraph containing the selected edges and their endpoints.
    ///
    /// Endpoints appear once in input order, source before destination. Edges
    /// that cannot be resolved on this graph contribute no endpoints.
    /// As in `retainingEdges(_:)`, a symmetric undirected graph keeps both
    /// incidences. Supplying no edges produces an empty graph.
    ///
    /// - Complexity: As for `retainingEdges(_:)`, plus a pass over the input to
    ///   collect endpoints. Consumes the supplied sequence once.
    @inlinable
    public func induced(byEdges edges: some Sequence<EdgeDescriptor>) -> InducedSubgraph<SelectedEdges<Self>> {
        endpoints(of: edges, retaining: retainingEdges)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    @inlinable
    func endpoints(
        of edges: some Sequence<EdgeDescriptor>,
        retaining: ([EdgeDescriptor]) -> SelectedEdges<Self>
    ) -> InducedSubgraph<SelectedEdges<Self>> {
        var endpoints = OrderedSet<VertexDescriptor>()
        var selected: [EdgeDescriptor] = []
        let cancellation = GraphCancellation(Self.self)
        for edge in cancellation.elements(edges) {
            guard let source = source(of: edge), !cancellation.hasRunOut,
                let destination = destination(of: edge), !cancellation.hasRunOut
            else { continue }
            endpoints.append(source)
            guard !cancellation.hasRunOut else { break }
            endpoints.append(destination)
            selected.append(edge)
        }
        // Membership and its endpoints must describe the same selection.
        let retained = retaining(selected)
        return InducedSubgraph(base: retained, selected: cancellation.hasRunOut ? [] : endpoints)
    }
}

extension UndirectedIncidenceGraph where VertexDescriptor: Hashable {
    /// Retains selected edges and all vertices, including isolates. Edge identities
    /// let either orientation select an undirected edge even without hashable
    /// descriptors. On an asymmetric view, selection also matches the source.
    @_disfavoredOverload
    public func retainingEdges(_ edges: some Sequence<EdgeDescriptor>) -> SelectedEdges<Self> {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return SelectedEdges(filterEdges { _ in false }) }
        let symmetric = exposesBothIncidences
        func key(for edge: EdgeDescriptor) -> SelectionKey<EdgeIdentity, VertexDescriptor> {
            let identity = edgeIdentity(of: edge)
            return SelectionKey(identity: identity, source: symmetric || cancellation.hasRunOut ? nil : source(of: edge))
        }
        var keys = Set<SelectionKey<EdgeIdentity, VertexDescriptor>>()
        for edge in cancellation.elements(edges) {
            let key = key(for: edge)
            guard !cancellation.hasRunOut else { break }
            keys.insert(key)
        }
        guard !cancellation.hasRunOut else { return SelectedEdges(filterEdges { _ in false }) }
        return SelectedEdges(filterEdges { keys.contains(key(for: $0)) })
    }

    /// Retains selected edges and just their endpoints, ordered by first occurrence.
    /// Uses the same identity rules as `retainingEdges(_:)`.
    @_disfavoredOverload
    public func induced(byEdges edges: some Sequence<EdgeDescriptor>) -> InducedSubgraph<SelectedEdges<Self>> {
        endpoints(of: edges, retaining: retainingEdges)
    }
}

private struct SelectionKey<Identity: Hashable, Vertex: Hashable>: Hashable {
    let identity: Identity
    let source: Vertex?
}
