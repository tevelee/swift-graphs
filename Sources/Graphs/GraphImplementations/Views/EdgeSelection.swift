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
    ///   The view can retain those inputs in space proportional to their size.
    @inlinable
    public func retainingEdges(_ edges: some Sequence<EdgeDescriptor>) -> SelectedEdges<Self> {
        let cancellation = GraphCancellation(Self.self)
        let probe = self is any UndirectedIncidenceGraph ? filterVertices { _ in true } : nil
        let members = membershipDescriptors(for: cancellation.collected(edges), retaining: probe)
        let selection = cancellation.enabled ? Set(cancellation.elements(members)) : Set(members)
        // Hashing a descriptor can cancel even on the last insertion.
        guard !cancellation.hasRunOut else { return SelectedEdges(filterEdges { _ in false }) }
        if let probe { return probe.selecting(selection.contains) }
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
    /// descriptors. Ignores descriptors whose source cannot be resolved on this
    /// graph. On an asymmetric view, selection also matches the source.
    @_disfavoredOverload
    @inlinable
    public func retainingEdges(_ edges: some Sequence<EdgeDescriptor>) -> SelectedEdges<Self> {
        retainingIdentities(of: edges, endpointsKnown: false)
    }

    @inlinable
    func retainingIdentities(of edges: some Sequence<EdgeDescriptor>, endpointsKnown: Bool) -> SelectedEdges<Self> {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return SelectedEdges(filterEdges { _ in false }) }
        let probe = filterVertices { _ in true }
        let symmetric = probe.selectionIsSymmetric()
        // A matching numbers pairs locally. Validate supplied descriptors before
        // accepting their identities, even when both directions share one key.
        func key(for edge: EdgeDescriptor, validated: Bool) -> SelectionKey<EdgeIdentity, VertexDescriptor>? {
            var start: VertexDescriptor?
            if !validated || !symmetric {
                guard let source = source(of: edge) else { return nil }
                if !symmetric { start = source }
            }
            guard let identity = cancellation.checkedRead(edgeIdentity(of: edge)) else { return nil }
            return SelectionKey(identity: identity, source: start)
        }
        var keys = Set<SelectionKey<EdgeIdentity, VertexDescriptor>>()
        for edge in cancellation.elements(edges) {
            if let key = key(for: edge, validated: endpointsKnown) { keys.insert(key) }
        }
        guard !cancellation.hasRunOut else { return SelectedEdges(filterEdges { _ in false }) }
        return probe.selecting { edge in
            guard let key = key(for: edge, validated: true) else { return false }
            return keys.contains(key)
        }
    }

    /// Retains selected edges and just their endpoints, ordered by first occurrence.
    /// Uses the same identity rules as `retainingEdges(_:)`.
    @_disfavoredOverload
    @inlinable
    public func induced(byEdges edges: some Sequence<EdgeDescriptor>) -> InducedSubgraph<SelectedEdges<Self>> {
        endpoints(of: edges) { retainingIdentities(of: $0, endpointsKnown: true) }
    }
}

@usableFromInline
struct SelectionKey<Identity: Hashable, Vertex: Hashable>: Hashable {
    @usableFromInline let identity: Identity
    @usableFromInline let source: Vertex?

    @inlinable
    init(identity: Identity, source: Vertex?) {
        self.identity = identity
        self.source = source
    }
}

// The symmetry probe and the final predicate see the same raw inputs.
// Do not chain predicates here. The probe accepts every vertex and edge.
extension FilteredGraphView {
    @usableFromInline
    func selecting(_ keep: @escaping (EdgeDescriptor) -> Bool) -> SelectedEdges<Base> {
        var selected = base.filterEdges(where: keep)
        // Whole links preserve an independent list of representatives.
        // Row-based lists still need the original selection's order.
        selected.filtersEdges = usesSelectedRows
        selected.inputs = inputs
        return SelectedEdges(selected)
    }
}
