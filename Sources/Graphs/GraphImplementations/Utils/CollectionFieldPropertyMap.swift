/// A property map that reads and writes one field of a mutable collection's elements.
///
/// Use `withPropertyMap(for:_:)` on the collection to write changes back to it.
public struct CollectionFieldPropertyMap<Base: MutableCollection, Key, Value>: MutablePropertyMap {
    @usableFromInline var base: Base
    @usableFromInline let field: WritableKeyPath<Base.Element, Value>
    @usableFromInline let index: (Key) -> Base.Index

    @usableFromInline
    init(base: consuming Base, field: WritableKeyPath<Base.Element, Value>, index: @escaping (Key) -> Base.Index) {
        self.base = base
        self.field = field
        self.index = index
    }

    #if compiler(>=6.2)
        /// Accesses the field of the element addressed by `key`.
        @inlinable
        public subscript(key: Key) -> Value {
            set { base[index(key)][keyPath: field] = newValue }
            _read { yield base[index(key)][keyPath: field] }
            _modify { yield &base[index(key)][keyPath: field] }
        }
    #else
        /// Accesses the field of the element addressed by `key`.
        @inlinable
        public subscript(key: Key) -> Value {
            get { base[index(key)][keyPath: field] }
            set { base[index(key)][keyPath: field] = newValue }
        }
    #endif
}

extension MutableCollection {
    /// Runs `body` with a writable map from collection indices to an element field.
    ///
    /// Changes are written back to the collection, including when `body` throws.
    /// Use `\.self` to access whole elements.
    @inlinable
    public mutating func withPropertyMap<Field, Result>(
        for field: WritableKeyPath<Element, Field>,
        _ body: (inout CollectionFieldPropertyMap<Self, Index, Field>) throws -> Result
    ) rethrows -> Result {
        try withPropertyMap(for: field, index: { $0 }, body)
    }

    /// Runs `body` with a writable map from domain keys to an element field.
    ///
    /// Each key must resolve to a valid collection index. Changes are written back
    /// to the collection, including when `body` throws.
    @inlinable
    public mutating func withPropertyMap<Key, Field, Result>(
        for field: WritableKeyPath<Element, Field>,
        index: @escaping (Key) -> Index,
        _ body: (inout CollectionFieldPropertyMap<Self, Key, Field>) throws -> Result
    ) rethrows -> Result {
        var map = CollectionFieldPropertyMap(base: consume self, field: field, index: index)
        defer { self = map.base }
        return try body(&map)
    }
}
