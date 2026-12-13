private struct DerivedMap<Key, Value>: PropertyMap {
    let read: (Key) -> Value
    subscript(key: Key) -> Value { read(key) }
}
extension PropertyMap {
    /// Transforms values at read time.
    public func mapValues<T>(_ transform: @escaping (Value) -> T) -> some PropertyMap<Key, T> {
        DerivedMap<Key, T> { transform(self[$0]) }
    }
    /// Changes the key domain, for example `prices.pullback(\Stop.id)`.
    public func pullback<Input>(_ transform: @escaping (Input) -> Key) -> some PropertyMap<Input, Value> {
        DerivedMap<Input, Value> { self[transform($0)] }
    }
    /// Reads both maps in order at the same key and combines the values.
    public func combining<Other: PropertyMap, T>(_ other: Other, _ combine: @escaping (Value, Other.Value) -> T) -> some PropertyMap<Key, T>
    where Other.Key == Key {
        DerivedMap<Key, T> { combine(self[$0], other[$0]) }
    }
    /// Runs a synchronous observer once after each lookup.
    public func observingReads(_ observe: @escaping (Key, Value) -> Void) -> some PropertyMap<Key, Value> {
        DerivedMap<Key, Value> { key in
            let value = self[key]
            observe(key, value)
            return value
        }
    }
}
extension PropertyMap where Key: Hashable {
    /// Copies the first reading of each distinct key, including optional nil values.
    public func materialized(for keys: some Sequence<Key>) -> [Key: Value] {
        var result: [Key: Value] = [:]
        for key in keys where result.index(forKey: key) == nil {
            result.updateValue(self[key], forKey: key)
        }
        return result
    }
}
