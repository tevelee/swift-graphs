extension SingleSourceShortestPaths {
    /// Reads saved distances. An unlisted vertex returns nil, distinct from a recorded infinite cost.
    public var distanceMap: some PropertyMap<Vertex, Cost<Weight>?> {
        SparsePropertyMap(distances)
    }
    /// Reads predecessor edges. The root and unreachable vertices have no predecessor.
    public var predecessorMap: some PropertyMap<Vertex, Edge?> {
        DictionaryPropertyMap(predecessors, defaultValue: nil)
    }
}
