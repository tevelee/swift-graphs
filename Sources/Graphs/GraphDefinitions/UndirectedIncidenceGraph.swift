/// An incidence graph with two oriented incidences for each stored undirected edge.
/// Both incidences of a loop belong to its single vertex.
///
/// Give separately addressable parallel edges distinct identities. When the
/// base graph uses equal edge values as the same descriptor, each occurrence
/// still contributes two incidences and all copies share the same identity.
/// Count occurrences in the edge list to preserve multiplicity.
public protocol UndirectedIncidenceGraph<VertexDescriptor, EdgeDescriptor>: IncidenceGraph {
    /// A key for the underlying edge, independent of traversal direction.
    associatedtype EdgeIdentity: Hashable

    /// Returns the same key for the two incidences of one edge.
    /// Use this key for properties shared by both directions. A set of keys
    /// counts distinct identities and can undercount repeated edge values.
    func edgeIdentity(of edge: EdgeDescriptor) -> EdgeIdentity

    /// Whether every edge appears with both of its incidences.
    ///
    /// A view can conform and still hide one of the two, like a filter that keeps a single direction.
    /// Algorithms then follow the graph as a directed one. The default is `true`. A wrapper returns its
    /// base's value.
    var exposesBothIncidences: Bool { get }
}

extension UndirectedIncidenceGraph {
    /// `true`, for a graph that lists each edge at both of its endpoints.
    @inlinable
    public var exposesBothIncidences: Bool { true }
}

extension Graph {
    /// Whether outgoing edges reach every neighbor, so that incoming edges would only repeat them.
    @inlinable
    var isUndirected: Bool { (self as? any UndirectedIncidenceGraph)?.exposesBothIncidences ?? false }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Recovering both descriptors requires access to the original rows for these graphs.
    @usableFromInline
    var needsReverseIncidenceScan: Bool { isUndirected && reverseIncidence == nil }

    // Only use this after checking symmetry. A paired view can have oriented
    // descriptors even when the source provides no edge list.
    private var reverseIncidence: ((EdgeDescriptor) -> EdgeDescriptor)? {
        func reverse<G: PairedEdgeList>(_ graph: G) -> ((EdgeDescriptor) -> EdgeDescriptor)? {
            graph.opposite(of:) as? (EdgeDescriptor) -> EdgeDescriptor
        }
        func flip<G: PairedIncidenceSource>(_: G) -> ((EdgeDescriptor) -> EdgeDescriptor)? {
            let opposite: (G.EdgeDescriptor) -> G.EdgeDescriptor = { $0.opposite }
            return opposite as? (EdgeDescriptor) -> EdgeDescriptor
        }
        if let paired = self as? any PairedEdgeList { return reverse(paired) }
        if let source = self as? any PairedIncidenceSource { return flip(source) }
        return nil
    }

    /// Record the visible descriptors of selected edges without retaining the graph in the result.
    /// Search each destination once, including when many selected edges lead to the same vertex.
    @usableFromInline
    func membershipDescriptors(
        for selected: [EdgeDescriptor],
        retaining probe: FilteredGraphView<Self>? = nil,
        reverseRows: [VertexDescriptor: [EdgeDescriptor]]? = nil
    ) -> [EdgeDescriptor] {
        guard !selected.isEmpty, let view = self as? any UndirectedIncidenceGraph,
            probe?.selectionIsSymmetric() ?? view.exposesBothIncidences
        else { return selected }

        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return [] }

        if let opposite = reverseIncidence {
            if cancellation.enabled { return selected + cancellation.elements(selected).lazy.map(opposite) }
            return selected + selected.lazy.map(opposite)
        }

        func includingReverse<G: UndirectedIncidenceGraph>(_ graph: G) -> [EdgeDescriptor] {
            // Opening the existential keeps the client's concrete identity type and equality.
            guard let identity = graph.edgeIdentity(of:) as? (EdgeDescriptor) -> G.EdgeIdentity else { return selected }
            // Equal parallel edges can be listed in opposite directions. Each listed occurrence
            // needs one reverse incidence at its destination, even when both rows share an identity.
            var missing: [VertexDescriptor: [G.EdgeIdentity: Int]] = [:]
            for edge in selected {
                guard !cancellation.hasRunOut else { return [] }
                if let vertex = destination(of: edge), !cancellation.hasRunOut {
                    missing[vertex, default: [:]][identity(edge), default: 0] += 1
                }
            }
            var members = selected
            // A sorted selection already keeps both orders. For a plain
            // graph, save only rows consumed by this search. Other vertices
            // must still support lazy traversal of the original sequence.
            var saved: [VertexDescriptor: [EdgeDescriptor]] = [:]
            let capture = probe != nil && !(self is any RepeatableIncidenceRows)
            for (vertex, counts) in missing {
                guard !cancellation.hasRunOut else { return [] }
                var remaining = counts
                func include(_ edge: EdgeDescriptor) {
                    let key = identity(edge)
                    guard let count = remaining[key], count > 0 else { return }
                    members.append(edge)
                    // An edge selection keeps every matching incidence, including both ends of a loop.
                    if probe == nil { remaining[key] = count - 1 }
                }

                if let reverseRows {
                    cancellation.forEach(reverseRows[vertex] ?? [], include)
                    continue
                }
                if let row = probe?.inputs?.listing?(vertex) ?? probe?.inputs?.row?(vertex) {
                    for edge in cancellation.elements(row) { include(edge) }
                    continue
                }
                var row: [EdgeDescriptor] = []
                for edge in cancellation.elements(outgoingEdges(of: vertex)) {
                    if capture { row.append(edge) }
                    include(edge)
                }
                if capture { saved[vertex] = row }
            }
            if !saved.isEmpty, !cancellation.hasRunOut {
                probe?.inputs?.row = { saved[$0]?.lazy.map(unchangedIncidence) }
            }
            return members
        }

        return includingReverse(view)
    }
}

extension IncidenceGraph where Self: EdgeListGraph, VertexDescriptor: Hashable {
    /// The listed edges followed by the same edges in the opposite direction, or `nil` for a directed graph.
    ///
    /// Flow can use an undirected edge either way, so a flow network needs a descriptor for each direction.
    /// A loop has a single direction because it leads back to its own vertex.
    @usableFromInline
    func edgesInBothDirections() -> [EdgeDescriptor]? {
        guard isUndirected else { return nil }
        let cancellation = GraphCancellation(Self.self)
        let listed = cancellation.collected(edges())
        var links: [EdgeDescriptor] = []
        links.reserveCapacity(listed.count)
        for edge in listed {
            guard !cancellation.hasRunOut else { return [] }
            let start = source(of: edge)
            guard !cancellation.hasRunOut else { return [] }
            let end = destination(of: edge)
            guard !cancellation.hasRunOut else { return [] }
            if start != end { links.append(edge) }
        }
        let both = listed + membershipDescriptors(for: links).dropFirst(links.count)
        return cancellation.hasRunOut ? [] : both
    }
}
