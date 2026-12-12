/// An incidence graph with two oriented incidences for each stored undirected edge.
/// Both incidences of a loop belong to its single vertex. Parallel edges have distinct identities.
public protocol UndirectedIncidenceGraph: IncidenceGraph {
    /// Identifies a stored edge independently of the direction it is traversed.
    associatedtype EdgeIdentity: Hashable

    /// Returns the same identity for the two incidences of one edge.
    func edgeIdentity(of edge: EdgeDescriptor) -> EdgeIdentity
}
