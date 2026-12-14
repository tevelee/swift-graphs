/// A vertex listing can be single-pass. Ask the graph for a fresh listing
/// per iterator while keeping the concrete iterator available to lazy maps.
@usableFromInline
struct RowSources<G: VertexListGraph>: Sequence {
    @usableFromInline let graph: G

    @inlinable init(_ graph: G) { self.graph = graph }

    @inlinable func makeIterator() -> G.Vertices.Iterator {
        graph.vertices().makeIterator()
    }
}
