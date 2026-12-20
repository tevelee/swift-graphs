import OrderedCollections

/// A shared read cache for stable inputs. Confine it to one execution context.
/// Cached hits skip the base reader and its observers. Rebuild dependent maps after inputs change.
/// A bounded cache keeps keys in order of last use. Updating that order takes expected amortized constant time.
public final class MemoizedPropertyMap<Base: PropertyMap>: PropertyMap where Base.Key: Hashable {
    @usableFromInline let base: Base
    @usableFromInline var unbounded: OrderedDictionary<Base.Key, Base.Value> = [:]
    @usableFromInline var bounded: BoundedCache<Base.Key, Base.Value>?

    // A nested read or invalidation can move a retained key to another slot.
    @usableFromInline var version: UInt = 0

    // One slot per synchronous miss. Invalidating a pending key clears
    // its slot. A nested read gets its own slot even for the same key.
    @usableFromInline var pending: [Base.Key?] = []

    init(_ base: Base, capacity: Int?) {
        if let capacity { bounded = BoundedCache(capacity: capacity) }
        self.base = base
    }

    /// Reads once per key until eviction or invalidation. Cancelled computations are never inserted.
    @inlinable
    public subscript(key: Base.Key) -> Base.Value {
        if let hit = cachedValue(for: key) { return hit }
        pending.append(.some(key))
        let value = base[key]
        if pending.removeLast() != nil && !Task.isCancelled { store(value, for: key) }
        return value
    }

    @inlinable
    func cachedValue(for key: Base.Key) -> Base.Value? {
        guard bounded != nil else {
            let values = unbounded
            return values[key]
        }
        let start = version
        guard let hit = bounded?.entry(for: key) else { return nil }
        if let index = hit.index {
            if version == start {
                bounded?.touch(at: index)
            } else {
                // Relocate a surviving key once. Another callback can change
                // the slots on every comparison.
                let current = version
                let positions = bounded?.positions
                if let slot = positions?[key], version == current { bounded?.touch(at: slot) }
            }
        }
        return hit.value
    }

    @usableFromInline
    func store(_ value: Base.Value, for key: Base.Key) {
        if bounded != nil {
            version &+= 1
            bounded?.insert(value, for: key)
        } else {
            unbounded.updateValue(value, forKey: key)
        }
    }

    /// Discards the cached value for one key, including a cached nil.
    /// An active read of this key can finish but cannot refill the cache.
    public func invalidate(_ key: Base.Key) {
        for index in pending.indices where pending[index] == .some(key) { pending[index] = nil }
        version &+= 1
        if bounded != nil { bounded?.remove(key) } else { unbounded.removeValue(forKey: key) }
    }

    /// Discards all cached values, including cached nils.
    /// Only reads started after this call can populate the cache again.
    public func invalidate() {
        for index in pending.indices { pending[index] = nil }
        version &+= 1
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
