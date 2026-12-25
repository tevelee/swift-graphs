extension Graph where VertexDescriptor: Hashable {
    /// Makes a sparse, writable vertex map.
    @inlinable
    public func makeVertexMap<Value>(default value: Value) -> DictionaryPropertyMap<VertexDescriptor, Value> {
        .init(defaultValue: value)
    }
}
extension Graph where EdgeDescriptor: Hashable {
    /// Makes a sparse, writable edge map.
    @inlinable
    public func makeEdgeMap<Value>(default value: Value) -> DictionaryPropertyMap<EdgeDescriptor, Value> {
        .init(defaultValue: value)
    }
}
extension MutablePropertyMap {
    /// Creates dictionary storage for a caller-supplied default.
    @inlinable
    public static func sparse<K, V>(default value: V) -> Self where Self == DictionaryPropertyMap<K, V> {
        .init(defaultValue: value)
    }
    /// Creates an initially empty map, for example `storingIn: .sparse()` in a distance query.
    @inlinable
    public static func sparse<K, V>() -> Self where Self == DictionaryPropertyMap<K, V?> {
        .init(defaultValue: nil)
    }
}
