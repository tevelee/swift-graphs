/// A protocol for property maps that provide read-only access to values by key.
///
/// Property maps are used to associate additional data with graph elements
/// (vertices or edges) without modifying the graph structure itself.
public protocol PropertyMap<Key, Value> {
    /// The type of keys used to access values.
    associatedtype Key

    /// The type of values stored in the map.
    associatedtype Value

    /// Accesses the value associated with the given key.
    ///
    /// - Parameter key: The key to look up
    /// - Returns: The value associated with the key
    subscript(key: Key) -> Value { get }
}

/// A protocol for property maps that provide read-write access to values by key.
///
/// Mutable property maps allow both reading and writing values associated
/// with graph elements.
public protocol MutablePropertyMap<Key, Value>: PropertyMap {
    /// Accesses the value associated with the given key for reading and writing.
    ///
    /// - Parameter key: The key to look up or set
    /// - Returns: The value associated with the key
    subscript(key: Key) -> Value { get set }

    /// Removes a stored value, restoring the map's default for the key.
    ///
    /// Maps without removable entries evaluate `defaultValue` as a fallback. Maps
    /// with their own removal operation can avoid constructing that fallback.
    /// The default preserves compatibility with maps that only implement a subscript.
    mutating func removeValue(forKey key: Key, defaultValue: @autoclosure () -> Value)
}

extension MutablePropertyMap {
    /// Calls `update` once with mutable access to this map and returns the resulting map.
    ///
    /// Start with a fresh map to fill it in one expression. A retained value-semantic
    /// map keeps its original entries. If the map shares mutable storage, writes
    /// remain visible through other references even when `update` throws.
    @inlinable
    public consuming func updating(_ update: (inout Self) throws -> Void) rethrows -> Self {
        try update(&self)
        return self
    }

    /// Builds a table by evaluating keys in the supplied dependency order.
    ///
    /// Each step reads seed values and results from earlier steps, then replaces the value for
    /// its key. Supply a dependency-first order for an acyclic recurrence, such as DFS postorder
    /// when a vertex depends on its successors. The map determines storage and lookup cost.
    ///
    /// The table starts as a copy of `self`. A value-semantic map such as
    /// ``DictionaryPropertyMap`` keeps the original entries intact. If copies
    /// share mutable storage, the caller sees each write through the original
    /// map, including completed writes when `evaluate` throws.
    @inlinable
    public func tabulating(
        _ keys: some Sequence<Key>,
        _ evaluate: (Key, (Key) -> Value) throws -> Value
    ) rethrows -> Self {
        var table = self
        try table.tabulate(keys, evaluate)
        return table
    }

    /// Updates the supplied keys in order, reading seed values and prior writes from this map.
    ///
    /// If evaluation throws, completed writes remain in the map and the failing step is skipped.
    @inlinable
    public mutating func tabulate(
        _ keys: some Sequence<Key>,
        _ evaluate: (Key, (Key) -> Value) throws -> Value
    ) rethrows {
        for key in keys {
            let value = try evaluate(key) { self[$0] }
            self[key] = value
        }
    }

    /// Restores the supplied fallback value for maps without removable entries.
    @inlinable
    public mutating func removeValue(forKey key: Key, defaultValue: @autoclosure () -> Value) {
        self[key] = defaultValue()
    }
}
