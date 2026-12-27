// A settled search can return a temporary miss inside a synchronous callback.
// Carry that restriction through map adapters even when a transform replaces
// the miss with a non-optional value. Ordinary maps need no check.
@usableFromInline
protocol ConditionalMemoization {
    var canMemoize: (() -> Bool)? { get }
}

extension PropertyMap {
    @inlinable
    var memoizationCheck: (() -> Bool)? {
        (self as? any ConditionalMemoization)?.canMemoize
    }

    @inlinable
    func memoizationCheck(including other: some PropertyMap) -> (() -> Bool)? {
        guard let first = memoizationCheck else { return other.memoizationCheck }
        guard let second = other.memoizationCheck else { return first }
        return { first() && second() }
    }
}

/// A shared read cache for stable inputs. Confine it to one execution context.
/// Cached hits skip the base reader and its observers. Rebuild dependent maps after inputs change.
/// A bounded cache keeps keys in order of last use. Updating that order takes expected amortized constant time.
public final class MemoizedPropertyMap<Base: PropertyMap>: PropertyMap where Base.Key: Hashable {
    @usableFromInline let base: Base
    @usableFromInline let canMemoize: (() -> Bool)?
    @usableFromInline var cache: PropertyCache<Base.Key, Base.Value>

    // One slot per synchronous miss. Invalidating a pending key clears
    // its slot. A nested read gets its own slot even for the same key.
    @usableFromInline var pending: [Base.Key?] = []

    @inlinable
    init(_ base: Base, capacity: Int?) {
        cache = PropertyCache(capacity: capacity)
        self.base = base
        canMemoize = base.memoizationCheck
    }

    /// Reads once per key until eviction or invalidation. Cancelled computations are never inserted.
    /// A callback from an active settled search can use cached results, but misses
    /// on maps derived from that search are retried outside the callback.
    @inlinable @inline(__always)
    public subscript(key: Base.Key) -> Base.Value {
        let version = cache.version
        if cache.capacity == 1 {
            if let first = cache.entries.first, first.key == key { return first.value }
            guard version == cache.version else { return base[key] }
            return load(key, hash: 0, version: version)
        }
        let probe = cache.probe(key)
        if let hit = probe.entry {
            if cache.tracksOrder {
                if version == cache.version {
                    cache.touch(hit.index)
                } else if let index = cache.index(of: hit.id, hash: probe.hash) {
                    cache.touch(index)
                }
            }
            return hit.value
        }
        guard version == cache.version else { return base[key] }
        return load(key, hash: probe.hash, version: version)
    }

    @inlinable @inline(never)
    func load(_ key: Base.Key, hash: Int, version: UInt) -> Base.Value {
        // Hits remain available while the search advances. A nested miss
        // must neither fill a pending entry nor evict a previously saved one.
        if canMemoize?() == false { return base[key] }
        pending.append(.some(key))
        let value = base[key]
        let current = cache.version
        // A nested read can fill a different key while the base computes
        // this value. Never overwrite an entry it already supplied.
        let missing = version == current || cache.probe(key).entry == nil
        if pending.removeLast() != nil && missing && current == cache.version && !Task.isCancelled {
            // Release displaced keys and values outside the modifying access.
            let expired = cache.insert(value, for: key, hash: hash)
            withExtendedLifetime(expired) {}
        }
        return value
    }

    /// Discards the cached value for one key, including a cached nil.
    /// An active read of this key can finish but cannot refill the cache.
    /// If hashing or comparing keys triggers a nested refresh, the new entry survives this call.
    @inlinable
    public func invalidate(_ key: Base.Key) {
        // Comparing a pending key can refresh the cache. Identify the original
        // entry first so that the removal below leaves a replacement alone.
        let version = cache.version
        let probe = cache.probe(key)
        for index in pending.indices where pending[index] == .some(key) { pending[index] = nil }
        guard let hit = probe.entry else {
            // Hashing or comparing a missing key can invalidate it before
            // the outer read has registered a pending computation.
            cache.invalidateProbe()
            return
        }
        guard let index = version == cache.version ? hit.index : cache.index(of: hit.id, hash: probe.hash) else { return }
        let removed = cache.remove(at: index)
        withExtendedLifetime(removed) {}
    }

    /// Discards all cached values, including cached nils.
    /// Only reads started after this call can populate the cache again.
    @inlinable
    public func invalidate() {
        for index in pending.indices { pending[index] = nil }
        let previous = cache
        cache = PropertyCache(capacity: previous.capacity, version: previous.version &+ 1)
        withExtendedLifetime(previous) {}
    }
}

extension MemoizedPropertyMap: ConditionalMemoization {}

extension PropertyMap where Key: Hashable {
    /// Shares repeated reads. Omit capacity to retain all keys, or pass zero to disable caching.
    /// For repeated algorithm queries, cache only completed results over a stable graph and costs.
    @inlinable
    public func memoized(capacity: Int? = nil) -> MemoizedPropertyMap<Self> {
        .init(self, capacity: capacity)
    }
}
