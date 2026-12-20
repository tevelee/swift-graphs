// Probe a snapshot with caller-defined hashing and equality. Writes use only
// integer hashes and slots, so a key callback never runs during mutation.
@usableFromInline
struct PropertyCache<Key: Hashable, Value> {
    @usableFromInline
    struct Entry {
        @usableFromInline let key: Key
        @usableFromInline let value: Value
        @usableFromInline let id: UInt
        @usableFromInline let hash: Int
        @usableFromInline var next: Int?
    }

    @usableFromInline let capacity: Int?
    @usableFromInline private(set) var version: UInt
    @usableFromInline private(set) var entries: [Entry] = []
    @usableFromInline private(set) var heads: [Int: Int] = [:]
    private var order = RecencyOrder()

    init(capacity: Int?, version: UInt = 0) {
        if let capacity { precondition(capacity >= 0) }
        self.capacity = capacity
        self.version = version
    }

    @inlinable var tracksOrder: Bool { (capacity ?? 0) > 1 }

    @inlinable @inline(__always)
    func probe(_ key: Key) -> (hash: Int, entry: (index: Int, id: UInt, value: Value)?) {
        if capacity == 1 {
            guard let first = entries.first, first.key == key else { return (0, nil) }
            return (0, (0, first.id, first.value))
        }
        if capacity == 0 { return (0, nil) }
        let hash = key.hashValue
        var position = heads[hash]
        while let index = position {
            let entry = entries[index]
            if entry.key == key { return (hash, (index, entry.id, entry.value)) }
            position = entry.next
        }
        return (hash, nil)
    }

    // A nested removal can move the last entry. Never confuse a replacement
    // for the original entry, even when both keys are equal.
    @usableFromInline
    func index(of id: UInt, hash: Int) -> Int? {
        if capacity == 1 { return entries.first?.id == id ? 0 : nil }
        var position = heads[hash]
        while let index = position {
            if entries[index].id == id { return index }
            position = entries[index].next
        }
        return nil
    }

    @usableFromInline
    mutating func touch(_ index: Int) {
        order.touch(index)
    }

    @usableFromInline
    mutating func insert(_ value: Value, for key: Key, hash: Int) -> Entry? {
        guard capacity != 0 else { return nil }
        version &+= 1
        let index: Int
        var expired: Entry?
        if entries.count == capacity {
            index = order.oldest ?? 0
            expired = entries[index]
            redirect(index, to: entries[index].next)
            entries[index] = Entry(key: key, value: value, id: version, hash: hash, next: heads[hash])
        } else {
            index = entries.count
            entries.append(Entry(key: key, value: value, id: version, hash: hash, next: heads[hash]))
        }
        if capacity != 1 { heads[hash] = index }
        if tracksOrder { order.touch(index) }
        return expired
    }

    @usableFromInline
    mutating func remove(at index: Int) -> Entry {
        let removed = entries[index]
        version &+= 1
        redirect(index, to: entries[index].next)
        if tracksOrder { order.remove(index) }
        let last = entries.count - 1
        if index != last {
            redirect(last, to: index)
            entries[index] = entries[last]
        }
        entries.removeLast()
        return removed
    }

    // Only keys with exactly the same hash share a chain.
    private mutating func redirect(_ index: Int, to replacement: Int?) {
        guard capacity != 1 else { return }
        let hash = entries[index].hash
        if heads[hash] == index {
            heads[hash] = replacement
            return
        }
        var position = heads[hash]
        while let previous = position {
            if entries[previous].next == index {
                entries[previous].next = replacement
                return
            }
            position = entries[previous].next
        }
    }
}
