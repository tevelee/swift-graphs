extension GraphPath {
    /// Walks the saved vertices and edges together, preserving traversal direction.
    public var steps: some Sequence<(source: Vertex, edge: Edge, destination: Vertex)> {
        zip(zip(vertices, edges), vertices.dropFirst()).lazy.map { ($0.0.0, $0.0.1, $0.1) }
    }
    /// Sums an edge property over the path, counting repeated edges each time.
    @inlinable
    public func total<Value: AdditiveArithmetic>(using values: some PropertyMap<Edge, Value>) -> Value {
        edges.sum(of: values)
    }
}
