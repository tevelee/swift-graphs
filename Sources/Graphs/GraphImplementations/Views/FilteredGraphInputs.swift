// Copies, narrower filters and reversed rows share raw inputs, never visibility decisions.
// A row created before the symmetry check consults the same storage at iteration time.
@usableFromInline
final class FilteredGraphInputs<Vertex, Edge> {
    @usableFromInline var vertices: [Vertex]?
    var edges: [Edge]?

    // A provider can hand out a collection only once. Keep the collection
    // itself so an early symmetry decision need not materialize its suffix.
    private var vertexListing: (any Collection)?
    private var edgeListing: (any Sequence)?

    @usableFromInline
    func suppliedVertices<G: VertexListGraph>(_ graph: G) -> G.Vertices {
        if let listing = vertexListing as? G.Vertices { return listing }
        let listing = graph.vertices()
        if !(G.self is any RepeatableIncidenceRows.Type), !graph.hasRunOut {
            vertexListing = listing as? any Collection
        }
        return listing
    }

    func suppliedEdges<G: EdgeListGraph>(_ graph: G) -> G.Edges {
        if let listing = edgeListing as? G.Edges { return listing }
        let listing = graph.edges()
        if !(G.self is any RepeatableIncidenceRows.Type), graph.canReplayEdgeListing, !graph.hasRunOut {
            edgeListing = listing
        }
        return listing
    }

    @usableFromInline var row: ((Vertex) -> LazyMapSequence<[Edge], Edge>)?
    @usableFromInline var paired: SharedIncidenceRows<Vertex, Edge>?
    @usableFromInline var prefix: ((Vertex, Bool, GraphCancellation) -> (Int) -> Edge?)?
    @usableFromInline init() {}
}

// Mapping a stored edge to its forward incidence preserves repeatability.
private protocol RepeatableEdges {}
extension UndirectedGraphView.Edges: RepeatableEdges where Base.Edges: Collection {}

extension EdgeListGraph {
    // This describes one listing, not whether the provider can reopen it.
    var canReplayEdgeListing: Bool {
        Edges.self is any Collection.Type || Edges.self is any RepeatableEdges.Type
    }
}
