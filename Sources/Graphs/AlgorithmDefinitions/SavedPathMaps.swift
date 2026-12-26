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
