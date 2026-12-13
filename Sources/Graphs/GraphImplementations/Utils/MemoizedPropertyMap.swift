import OrderedCollections

/// A shared read cache for stable inputs. Confine it to one execution context.
/// Cached hits skip the base reader and its observers. Rebuild dependent maps after inputs change.
/// A bounded cache keeps keys in order of last use. Moving a key can take linear time in the capacity.
public final class MemoizedPropertyMap<Base: PropertyMap>: PropertyMap where Base.Key: Hashable {
    private let base: Base
    private let capacity: Int?
    private var entries: OrderedDictionary<Base.Key, Base.Value> = [:]

    init(_ base: Base, capacity: Int?) {
        if let capacity { precondition(capacity >= 0) }
        self.base = base
        self.capacity = capacity
    }

    /// Reads once per key until eviction or invalidation. Cancelled computations are never inserted.
    public subscript(key: Base.Key) -> Base.Value {
        if let value = entries[key] {
            if capacity != nil {
                entries.removeValue(forKey: key)
                entries.updateValue(value, forKey: key)
            }
            return value
        }
        let value = base[key]
        guard capacity != 0, !Task.isCancelled else { return value }
        if let capacity, entries.count == capacity { entries.removeFirst() }
        entries.updateValue(value, forKey: key)
        return value
    }

    /// Discards the cached value for one key, including a cached nil.
    public func invalidate(_ key: Base.Key) {
        entries.removeValue(forKey: key)
    }

    /// Discards all cached values, including cached nils.
    public func invalidate() { entries.removeAll() }
}
extension PropertyMap where Key: Hashable {
    /// Shares repeated reads. Omit capacity to retain all keys, or pass zero to disable caching.
    /// For repeated algorithm queries, cache only completed results over a stable graph and costs.
    public func memoized(capacity: Int? = nil) -> MemoizedPropertyMap<Self> {
        .init(self, capacity: capacity)
    }
}
