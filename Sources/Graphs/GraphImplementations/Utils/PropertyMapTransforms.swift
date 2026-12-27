extension PropertyMap {
    /// Transforms values at read time.
    @inlinable
    public func mapValues<T>(_ transform: @escaping (Value) -> T) -> some PropertyMap<Key, T> {
        ComputedPropertyMap<Key, T>(canMemoize: memoizationCheck) { transform(self[$0]) }
    }
    /// Changes the key domain, for example `prices.pullback(\Stop.id)`.
    @inlinable
    public func pullback<Input>(_ transform: @escaping (Input) -> Key) -> some PropertyMap<Input, Value> {
        ComputedPropertyMap<Input, Value>(canMemoize: memoizationCheck) { self[transform($0)] }
    }
    /// Reads both maps in order at the same key and combines the values.
    @inlinable
    public func combining<Other: PropertyMap, T>(_ other: Other, _ combine: @escaping (Value, Other.Value) -> T) -> some PropertyMap<Key, T>
    where Other.Key == Key {
        ComputedPropertyMap<Key, T>(canMemoize: memoizationCheck(including: other)) { combine(self[$0], other[$0]) }
    }
    /// Runs a synchronous observer once after each lookup.
    @inlinable
    public func observingReads(_ observe: @escaping (Key, Value) -> Void) -> some PropertyMap<Key, Value> {
        ComputedPropertyMap<Key, Value>(canMemoize: memoizationCheck) { key in
            let value = self[key]
            observe(key, value)
            return value
        }
    }
}
extension PropertyMap where Key: Hashable {
    /// Copies the first reading of each distinct key, including optional nil values.
    @inlinable
    public func materialized(for keys: some Sequence<Key>) -> [Key: Value] {
        var result: [Key: Value] = [:]
        for key in keys where result.index(forKey: key) == nil {
            result.updateValue(self[key], forKey: key)
        }
        return result
    }
}
