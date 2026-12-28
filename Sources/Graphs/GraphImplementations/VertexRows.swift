/// One source and zero or more outgoing destinations in an inline graph.
public struct Vertex<Value> {
    @usableFromInline let source: Value
    @usableFromInline let destinations: [Value]

    /// Use `Vertex("A", to: "B", "C")` for two edges or `Vertex("D")` for an isolated vertex.
    @inlinable
    public init(_ source: Value, to destinations: Value...) {
        self.source = source
        self.destinations = destinations
    }
}

extension Vertex: Sendable where Value: Sendable {}

extension InlineGraph where Edge == SimpleEdge<VertexDescriptor> {
    /// Lists declared vertices first, then destination-only vertices. Repeated rows append edges in order.
    @inlinable
    public init(@ArrayBuilder<Graphs.Vertex<VertexDescriptor>> _ rows: () -> [Graphs.Vertex<VertexDescriptor>]) {
        self.init()
        let rows = rows()
        for row in rows { addVertex(row.source) }
        for row in rows {
            for target in row.destinations { addEdge(from: row.source, to: target) }
        }
    }
}
