/// A dense property map that stores values in an array using caller-supplied indices.
///
/// The index of a key must remain stable and be in `0..<count`. Give keys distinct
/// indices when they need independent values. Keys can be vertex or edge descriptors,
/// or any other type.
public struct IndexedPropertyMap<Key, Value>: MutablePropertyMap {
    @usableFromInline var slots: [Value]
    @usableFromInline let index: (Key) -> Int

    /// All stored values in slot order, including unused slots.
    ///
    /// Reading the array skips the index function. Keys that share a slot contribute
    /// one value. For a map made by ``DescriptorIndex``, positions match its descriptors.
    /// The array can cross tasks when `Value` is `Sendable`, even if the index captures
    /// local state. Later writes to the map leave the array unchanged.
    /// - Complexity: O(1). The array shares storage until a write requires a copy.
    @inlinable public var values: [Value] { slots }

    /// Creates a map with `count` slots initialized to `value`.
    ///
    /// For integer keys, omitting `index` uses each key directly as its slot.
    @inlinable
    public init(count: Int, repeating value: Value, index: @escaping (Key) -> Int = { (key: Int) in key }) {
        slots = Array(repeating: value, count: count)
        self.index = index
    }

    /// Replaces every slot without calling the index function.
    /// - Complexity: O(n) for n stored values.
    @inlinable
    public mutating func fill(with value: Value) {
        for index in slots.indices { slots[index] = value }
    }

    #if compiler(>=6.2)
        /// Accesses the value in the slot addressed by `key`.
        @inlinable
        public subscript(key: Key) -> Value {
            _read { yield slots[index(key)] }
            _modify { yield &slots[index(key)] }
        }
    #else
        /// Accesses the value in the slot addressed by `key`.
        @inlinable
        public subscript(key: Key) -> Value {
            get { slots[index(key)] }
            set { slots[index(key)] = newValue }
        }
    #endif
}

extension MutablePropertyMap {
    /// Creates an array-backed map addressed by integer keys in `0..<count`.
    @inlinable
    public static func indexed<V>(count: Int, repeating value: V) -> Self where Self == IndexedPropertyMap<Int, V> {
        .init(count: count, repeating: value)
    }

    /// Creates an array-backed map addressed by a key's integer property.
    @inlinable
    public static func indexed<K, V>(count: Int, repeating value: V, index: KeyPath<K, Int>) -> Self where Self == IndexedPropertyMap<K, V> {
        .init(count: count, repeating: value) { $0[keyPath: index] }
    }

    /// Creates an array-backed map with a slot for each index in `0..<count`.
    @inlinable
    public static func indexed<K, V>(
        count: Int,
        repeating value: V,
        index: @escaping (K) -> Int
    ) -> Self where Self == IndexedPropertyMap<K, V> {
        .init(count: count, repeating: value, index: index)
    }
}
