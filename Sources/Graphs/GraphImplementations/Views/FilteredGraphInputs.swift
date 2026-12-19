extension FilteredGraphInputs {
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
