extension SingleSourceShortestPaths {
    /// Reads saved distances. A negative cycle invalidates every entry. An unlisted vertex returns nil, distinct from a recorded infinite cost.
    public var distanceMap: some PropertyMap<Vertex, Cost<Weight>?> {
        (hasNegativeCycle ? [:] : distances).propertyMap
    }
    /// Reads predecessor edges. A negative cycle invalidates every entry. The root and unreachable vertices have no predecessor.
    public var predecessorMap: some PropertyMap<Vertex, Edge?> {
        DictionaryPropertyMap(hasNegativeCycle ? [:] : predecessors, defaultValue: nil)
    }
}

extension BoundPaths {
    /// Reads saved costs with the same missing, infinite and interrupted results as `distance(to:)`.
    public var distanceMap: some PropertyMap<Base.VertexDescriptor, Cost<Weight>?> {
        boundMap(paths.distanceMap)
    }

    /// Reads saved predecessor edges without reconstructing a path. Returns nil at the source,
    /// for missing predecessors, after a negative cycle or when a cancellable lookup is interrupted.
    public var predecessorMap: some PropertyMap<Base.VertexDescriptor, Base.EdgeDescriptor?> {
        boundMap(paths.predecessorMap)
    }

    private func boundMap<Value>(_ labels: some PropertyMap<Base.VertexDescriptor, Value?>) -> some PropertyMap<Base.VertexDescriptor, Value?> {
        let cancellation = GraphCancellation(Base.self)
        return graph.vertexMap { vertex -> Value? in
            guard let label = cancellation.checkedRead(labels[vertex]) else { return nil }
            return label
        }
    }
}
