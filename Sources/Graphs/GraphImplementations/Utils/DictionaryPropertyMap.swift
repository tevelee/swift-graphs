/// A property map implementation using a dictionary for storage.
///
/// This implementation provides efficient key-value storage with a default value
/// for keys that haven't been explicitly set. It's commonly used for storing
/// vertex and edge properties in graphs.
public struct DictionaryPropertyMap<Key: Hashable, Value> {
    @usableFromInline
    var values: [Key: Value]
    /// The value of keys that have none stored.
    public let defaultValue: Value

    /// Creates a new dictionary property map.
    ///
    /// - Parameter defaultValue: The value to return for keys that haven't been set
    @inlinable
    public init(defaultValue: Value) {
        self.init([:], defaultValue: defaultValue)
    }

    /// Creates a map containing the supplied entries, returning `defaultValue` for missing keys.
    @inlinable
    public init(_ values: [Key: Value], defaultValue: Value) {
        self.values = values
        self.defaultValue = defaultValue
    }

    /// Removes every stored entry so all keys read as `defaultValue` again.
    ///
    /// Pass `true` to retain the dictionary's capacity for subsequent writes.
    @inlinable
    public mutating func removeAll(keepingCapacity keepCapacity: Bool = false) {
        values.removeAll(keepingCapacity: keepCapacity)
    }
}

extension DictionaryPropertyMap: MutablePropertyMap {
    /// Removes the stored value so subsequent reads return this map's default.
    @inlinable
    public mutating func removeValue(forKey key: Key, defaultValue: @autoclosure () -> Value) {
        guard !values.isEmpty else { return }
        values.removeValue(forKey: key)
    }

    // Swift 5.9–6.1 crash in the SIL DiagnoseStaticExclusivity pass when _read/_modify
    // coroutines appear in @inlinable code (stack: DiagnoseStaticExclusivity::run()).
    // Fixed in Swift 6.2+. Plain get/set is the fallback.
    #if compiler(>=6.2)
        @inlinable
        public subscript(key: Key) -> Value {
            set { values[key] = newValue }
            _read { yield values[key] ?? defaultValue }
            // Yield the stored value directly so appends can reuse its buffer.
            _modify {
                let fallback = defaultValue
                yield &values[key, default: fallback]
            }
        }
    #else
        @inlinable
        public subscript(key: Key) -> Value {
            get { values[key] ?? defaultValue }
            set { values[key] = newValue }
        }
    #endif
}

extension DictionaryPropertyMap: Sendable where Key: Sendable, Value: Sendable {}

extension Graph where VertexDescriptor: Hashable {
    /// Creates an empty map for the properties of vertices.
    @inlinable
    public func makeVertexPropertyMap() -> DictionaryPropertyMap<VertexDescriptor, VertexPropertyValues> {
        .init(defaultValue: .init())
    }
}

extension Graph where EdgeDescriptor: Hashable {
    /// Creates an empty map for the properties of edges.
    @inlinable
    public func makeEdgePropertyMap() -> DictionaryPropertyMap<EdgeDescriptor, EdgePropertyValues> {
        .init(defaultValue: .init())
    }
}

extension Dictionary {
    #if compiler(>=6.2)
        /// Exposes optional dictionary lookups as a writable property map.
        ///
        /// Pass `&distances.propertyMap` to write results into this dictionary.
        /// Assigning the map to a separate variable gives it independent value semantics.
        @inlinable
        public var propertyMap: SparsePropertyMap<Key, Value> {
            get { SparsePropertyMap(self) }
            set { self = newValue.values }
            _modify {
                var map = SparsePropertyMap(consume self)
                defer { self = map.values }
                yield &map
            }
        }
    #else
        /// Exposes optional dictionary lookups as a writable property map.
        ///
        /// Pass `&distances.propertyMap` to write results into this dictionary.
        /// Assigning the map to a separate variable gives it independent value semantics.
        @inlinable
        public var propertyMap: SparsePropertyMap<Key, Value> {
            get { SparsePropertyMap(self) }
            set { self = newValue.values }
        }
    #endif
}

/// A dictionary's optional values, accessed through `dictionary.propertyMap`.
///
/// Missing keys read as `nil`. Assigning `nil` removes the entry. When `Element`
/// is optional, assigning `.some(nil)` stores a present entry with a nil value.
public struct SparsePropertyMap<Key: Hashable, Element>: MutablePropertyMap {
    @usableFromInline var values: [Key: Element]

    @inlinable init(_ values: [Key: Element] = [:]) {
        self.values = values
    }

    /// Removes every entry, including stored nil values, so all keys read as nil.
    ///
    /// Pass `true` to retain the dictionary's capacity for subsequent writes.
    @inlinable
    public mutating func removeAll(keepingCapacity keepCapacity: Bool = false) {
        values.removeAll(keepingCapacity: keepCapacity)
    }

    /// Removes the entry, including a stored nil. Missing keys already read as nil,
    /// so the map never evaluates the fallback.
    @inlinable
    public mutating func removeValue(forKey key: Key, defaultValue: @autoclosure () -> Element?) {
        values.removeValue(forKey: key)
    }

    #if compiler(>=6.2)
        /// Reads, sets or removes the dictionary entry at this key.
        @inlinable
        public subscript(key: Key) -> Element? {
            set { values[key] = newValue }
            _read { yield values[key] }
            _modify { yield &values[key] }
        }
    #else
        /// Reads, sets or removes the dictionary entry at this key.
        @inlinable
        public subscript(key: Key) -> Element? {
            get { values[key] }
            set { values[key] = newValue }
        }
    #endif
}

extension SparsePropertyMap: Sendable where Key: Sendable, Element: Sendable {}
