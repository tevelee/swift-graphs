import OrderedCollections

/// A shared read cache for stable inputs. Confine it to one execution context.
/// Cached hits skip the base reader and its observers. Rebuild dependent maps after inputs change.
/// A bounded cache keeps keys in order of last use. Updating that order takes expected amortized constant time.
public final class MemoizedPropertyMap<Base: PropertyMap>: PropertyMap where Base.Key: Hashable {
    private let base: Base
    private var unbounded: OrderedDictionary<Base.Key, Base.Value> = [:]
    private var bounded: BoundedCache<Base.Key, Base.Value>?

    init(_ base: Base, capacity: Int?) {
        if let capacity { bounded = BoundedCache(capacity: capacity) }
        self.base = base
    }

    /// Reads once per key until eviction or invalidation. Cancelled computations are never inserted.
    public subscript(key: Base.Key) -> Base.Value {
        if bounded != nil { return readBounded(key) }
        if let value = unbounded[key] { return value }
        let value = base[key]
        guard !Task.isCancelled else { return value }
        unbounded.updateValue(value, forKey: key)
        return value
    }

    private func readBounded(_ key: Base.Key) -> Base.Value {
        if let hit = bounded?.value(for: key) { return hit }
        let value = base[key]
        if !Task.isCancelled { bounded?.insert(value, for: key) }
        return value
    }

    /// Discards the cached value for one key, including a cached nil.
    public func invalidate(_ key: Base.Key) {
        if bounded != nil { bounded?.remove(key) } else { unbounded.removeValue(forKey: key) }
    }

    /// Discards all cached values, including cached nils.
    public func invalidate() {
        bounded?.removeAll()
        unbounded.removeAll()
    }
}
extension PropertyMap where Key: Hashable {
    /// Shares repeated reads. Omit capacity to retain all keys, or pass zero to disable caching.
    /// For repeated algorithm queries, cache only completed results over a stable graph and costs.
    public func memoized(capacity: Int? = nil) -> MemoizedPropertyMap<Self> {
        .init(self, capacity: capacity)
    }
}
