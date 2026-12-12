/// An incidence graph with two oriented incidences for each stored undirected edge.
/// Both incidences of a loop belong to its single vertex. Parallel edges have distinct identities.
public protocol UndirectedIncidenceGraph: IncidenceGraph {
    /// Identifies a stored edge independently of the direction it is traversed.
    associatedtype EdgeIdentity: Hashable

    /// Returns the same identity for the two incidences of one edge.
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
