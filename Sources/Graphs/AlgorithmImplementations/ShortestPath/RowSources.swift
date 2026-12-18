/// Each iterator starts its own single-pass listing on the first request.
/// A buffered graph can still supply vertices after cancellation. Check both
/// the source read and the strategy before publishing a row.
@usableFromInline
struct RowSources<G: VertexListGraph, Row>: Sequence {
    @usableFromInline let graph: G
    @usableFromInline let row: (G.VertexDescriptor) -> Row

    @inlinable init(_ graph: G, row: @escaping (G.VertexDescriptor) -> Row) {
        self.graph = graph
        self.row = row
    }

    @inlinable func makeIterator() -> UnfoldSequence<Row, G.Vertices.Iterator?> {
        let cancellation = GraphCancellation(G.self)
        return sequence(state: nil) { sources in
            guard !cancellation.hasRunOut else { return nil }
            if sources == nil { sources = graph.vertices().makeIterator() }
            guard !cancellation.hasRunOut, let source = sources?.next(), !cancellation.hasRunOut else { return nil }
            let result = row(source)
            return cancellation.hasRunOut ? nil : result
        }
    }
}
