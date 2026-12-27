/// A protocol for graphs that provide access to all edges.
///
/// An edge list graph allows enumeration of all edges in the graph and provides
/// the total edge count. This is useful for algorithms that need to process
/// all edges or when the graph structure is defined by its edge list.
public protocol EdgeListGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// The type of sequence returned when querying all edges.
    associatedtype Edges: Sequence<EdgeDescriptor>

    /// Returns all edges in the graph.
    ///
    /// - Returns: A sequence of all edge descriptors in the graph
    func edges() -> Edges

    /// The total number of edges in the graph.
    var edgeCount: Int { get }
}

extension EdgeListGraph where Edges: Collection {
    /// Counts the listed edges using the collection's `count`.
    /// - Complexity: The cost of obtaining the collection plus O(1) for
    ///   random-access collections or O(n) for other collections.
    @inlinable
    public var edgeCount: Int { edges().count }
}

extension EdgeListGraph where EdgeDescriptor: Equatable {
    // Keep an unqualified reference to `graph.contains` working as a vertex test.
    /// Whether this graph contains the supplied edge. Parallel edges with distinct
    /// descriptors remain separate. On a symmetric undirected graph either incidence
    /// matches the listed edge. A filter that splits a pair checks each direction separately.
    ///
    /// - Complexity: The cost of the edge listing and its membership test. An undirected
    ///   view can also check symmetry and resolve the source. An undirected grid
    ///   takes O(1) time. Other views may compare identities across the listing.
    @_disfavoredOverload
    @inlinable
    public func contains(edge: EdgeDescriptor) -> Bool {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return false }
        if let links = self as? any UndirectedIncidenceGraph, links.exposesBothIncidences {
            return containsLink(in: links)
        }
        guard cancellation.enabled else { return edges().contains(edge) }
        guard !cancellation.hasRunOut else { return false }
        return CancellableGraphView(base: self).edges().contains(edge) && !Task.isCancelled

        func containsLink<G: UndirectedIncidenceGraph>(in graph: G) -> Bool {
            // A matching numbers pairs from zero. A foreign incidence can have the same
            // number as a selected pair, so validate the descriptor before using its key.
            guard !cancellation.hasRunOut, let query = edge as? G.EdgeDescriptor,
                graph.source(of: query) != nil,
                let identity = graph.edgeIdentity(of:) as? (EdgeDescriptor) -> G.EdgeIdentity,
                let target = cancellation.checkedRead(identity(edge))
            else { return false }
            let listing = edges()
            if let found = containsPair(edge, in: listing, cancellation: cancellation) { return found }
            for candidate in cancellation.elements(listing) {
                guard let key = cancellation.checkedRead(identity(candidate)) else { return false }
                if key == target { return !cancellation.hasRunOut }
            }
            return false
        }
    }

    // Only these views guarantee that an identity has exactly two possible
    // descriptors. Other conformers can use arbitrary graph-local identities.
    @usableFromInline
    func containsPair(_ edge: EdgeDescriptor, in listing: Edges, cancellation: GraphCancellation) -> Bool? {
        // The caller has checked symmetry, including any filter that could split the pair.
        guard self is any PairedEdgeList || self is any PairedIncidenceSource,
            let incidence = edge as? any OrientedIncidence,
            !cancellation.hasRunOut, let found = listing._customContainsEquatableElement(edge)
        else { return nil }
        guard !cancellation.hasRunOut else { return false }
        if found { return true }
        guard let reverse = incidence.opposite as? EdgeDescriptor,
            let oppositeFound = listing._customContainsEquatableElement(reverse)
        else { return nil }
        return oppositeFound && !cancellation.hasRunOut
    }
}
