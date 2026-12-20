// Hits only relink neighboring slots. Once full, a miss reuses the oldest
// slot without moving other values. A single slot needs no index or links.
@usableFromInline
struct BoundedCache<Key: Hashable, Value> {
    @usableFromInline let capacity: Int
    @usableFromInline private(set) var positions: [Key: Int] = [:]
    @usableFromInline private(set) var entries: [(key: Key, value: Value)] = []
    private var order = RecencyOrder()

    @usableFromInline
    init(capacity: Int) {
        precondition(capacity >= 0)
        self.capacity = capacity
    }

    @usableFromInline
    mutating func removeAll() {
        self = Self(capacity: capacity)
    }

    // For a known hit in a multi-entry cache whose slots are unchanged.
    @usableFromInline
    mutating func touch(at index: Int) {
        order.touch(index)
    }

    // Key callbacks may change the live cache. Finish reading the entry
    // from a snapshot before updating the order of the surviving slots.
    @inlinable
    func entry(for key: Key) -> (value: Value, index: Int?)? {
        if capacity == 1 {
            guard !entries.isEmpty, entries[0].key == key else { return nil }
            return (entries[0].value, nil)
        }
        guard let index = positions[key] else { return nil }
        return (entries[index].value, index)
    }

    // A graph can add another representation of a key it already retains.
    @discardableResult
    mutating func insert(_ value: Value, for key: Key) -> Key? {
        guard capacity > 0 else { return nil }
        if capacity == 1 {
            guard !entries.isEmpty else {
                entries.append((key, value))
                return nil
            }
            let previous = entries[0].key
            guard previous != key else { return nil }
            entries[0] = (key, value)
            return previous
        }
        if let index = positions[key] {
            order.touch(index)
            return nil
        }
        let index: Int
        var expired: Key?
        if entries.count == capacity, let oldest = order.oldest {
            index = oldest
            let previous = entries[index].key
            expired = previous
            positions.removeValue(forKey: previous)
            entries[index] = (key, value)
        } else {
            index = entries.count
            entries.append((key, value))
        }
        positions[key] = index
        order.touch(index)
        return expired
    }

    mutating func remove(_ key: Key) {
        if capacity == 1 {
            if !entries.isEmpty && entries[0].key == key { entries.removeAll() }
            return
        }
        guard let index = positions.removeValue(forKey: key) else { return }
        order.remove(index)
        let last = entries.removeLast()
        if index < entries.count {
            entries[index] = last
            positions[last.key] = index
        }
    }
}

// Entries use the same indices as the cache's keys. Moving an entry changes
// only its neighbors, so a hit never shifts keys or rehashes a prefix.
private struct RecencyOrder {
    private struct Links {
        var older: Int?
        var newer: Int?
    }

    private var entries: [Links] = []
    private(set) var oldest: Int?
    private var newest: Int?

    // Record a hit or an append at the end of storage.
    mutating func touch(_ index: Int) {
        guard newest != index else { return }
        if index == entries.count {
            entries.append(Links(older: newest))
        } else {
            unlink(index)
            entries[index] = Links(older: newest)
        }
        link(index)
    }

    // The cache fills the gap with its last key. Relink that key at the
    // new index without changing its age relative to the remaining keys.
    mutating func remove(_ index: Int) {
        unlink(index)
        let last = entries.removeLast()
        if index < entries.count {
            entries[index] = last
            link(index)
        }
    }

    private mutating func unlink(_ index: Int) {
        let entry = entries[index]
        if let older = entry.older { entries[older].newer = entry.newer } else { oldest = entry.newer }
        if let newer = entry.newer { entries[newer].older = entry.older } else { newest = entry.older }
    }

    private mutating func link(_ index: Int) {
        let entry = entries[index]
        if let older = entry.older { entries[older].newer = index } else { oldest = index }
        if let newer = entry.newer { entries[newer].older = index } else { newest = index }
    }
}
