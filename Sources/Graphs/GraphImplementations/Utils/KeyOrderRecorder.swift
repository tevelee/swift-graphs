import OrderedCollections

/// Remembers the order in which an algorithm first writes each key.
///
/// A dictionary iterates in a different order in every process. A result built from one keeps this order to list its keys.
@usableFromInline
struct KeyOrderRecorder<Base: MutablePropertyMap>: MutablePropertyMap where Base.Key: Hashable {
    @usableFromInline var base: Base
    @usableFromInline var keys: OrderedSet<Base.Key> = []

    @inlinable
    init(_ base: Base) { self.base = base }

    @inlinable
    subscript(key: Base.Key) -> Base.Value {
        get { base[key] }
        set {
            base[key] = newValue
            keys.append(key)
        }
    }
}
