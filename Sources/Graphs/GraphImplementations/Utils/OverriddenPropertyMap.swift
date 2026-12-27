/// A read-only view that looks up each key in the overrides first and then in the base map.
///
/// The view stores both inputs and performs each lookup on demand.
public struct OverriddenPropertyMap<Base: PropertyMap, Overrides: PropertyMap>: PropertyMap
where Overrides.Key == Base.Key, Overrides.Value == Base.Value? {
    @usableFromInline let base: Base
    @usableFromInline let overrides: Overrides

    @inlinable
    internal init(base: Base, overrides: Overrides) {
        self.base = base
        self.overrides = overrides
    }

    /// Accesses the override for `key`, falling back to the base map only when the override is absent.
    @inlinable
    public subscript(key: Base.Key) -> Base.Value {
        overrides[key] ?? base[key]
    }
}

extension OverriddenPropertyMap: ConditionalMemoization {
    @usableFromInline var canMemoize: (() -> Bool)? { base.memoizationCheck(including: overrides) }
}

extension OverriddenPropertyMap: Sendable where Base: Sendable, Overrides: Sendable {}

extension PropertyMap {
    /// Returns a view that uses the supplied map's non-nil entries as overrides.
    ///
    /// For an optional base value, the override map can return `.some(nil)` to
    /// override with nil or `.none` to read the base value.
    @inlinable
    public func overriding<Overrides: PropertyMap<Key, Value?>>(_ overrides: Overrides) -> OverriddenPropertyMap<Self, Overrides> {
        .init(base: self, overrides: overrides)
    }
}

extension PropertyMap where Key: Hashable {
    /// Returns a view that uses the supplied dictionary's entries as overrides.
    ///
    /// A missing key falls back to this map. A present key with a nil value overrides it with nil.
    /// The view is `Sendable` when this map and the dictionary are both `Sendable`.
    @inlinable
    public func overriding(_ overrides: [Key: Value]) -> OverriddenPropertyMap<Self, SparsePropertyMap<Key, Value>> {
        overriding(overrides.propertyMap)
    }
}
