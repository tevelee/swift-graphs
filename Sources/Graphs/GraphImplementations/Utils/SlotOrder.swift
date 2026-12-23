/// The numbers from zero to a count, in an order that can change.
///
/// Each number has a label that grows along the order, so comparing two places takes constant time. A number that
/// moves gets a label between those of its new neighbors. If there is none left, the labels around it spread out.
/// That takes logarithmic time on average (Bender and others, "Two Simplified Algorithms for Maintaining Order in a List").
@usableFromInline
struct SlotOrder: Sendable {
    @usableFromInline
    struct Node: Sendable {
        @usableFromInline var label: UInt64 = 0
        // Minus one stands for no neighbor.
        @usableFromInline var previous = -1
        @usableFromInline var next = -1
    }

    @usableFromInline var nodes: [Node] = []
    @usableFromInline var first = -1
    @usableFromInline var last = -1

    /// The usual distance between labels at the ends, where most numbers arrive.
    private static let spacing: UInt64 = 1 << 32

    @usableFromInline
    init() {}

    /// Creates an order from a list that has every number below its count once.
    @usableFromInline
    init(_ slots: [Int]) {
        nodes = Array(repeating: Node(), count: slots.count)
        insert(slots, between: -1, and: -1)
    }

    @inlinable
    func isBefore(_ slot: Int, _ other: Int) -> Bool { nodes[slot].label < nodes[other].label }

    /// Adds the next number at the end.
    @usableFromInline
    mutating func append() {
        nodes.append(Node())
        insert([nodes.count - 1], between: last, and: -1)
    }

    /// Removes a number. Those above it go down by one.
    @usableFromInline
    mutating func remove(_ slot: Int) {
        unlink(slot)
        nodes.remove(at: slot)
        func moved(_ other: Int) -> Int { other > slot ? other - 1 : other }
        for index in nodes.indices {
            nodes[index].previous = moved(nodes[index].previous)
            nodes[index].next = moved(nodes[index].next)
        }
        (first, last) = (moved(first), moved(last))
    }

    /// Moves some numbers directly in front of another one, in the given order.
    @usableFromInline
    mutating func move(_ slots: [Int], before pivot: Int) {
        for slot in slots { unlink(slot) }
        insert(slots, between: nodes[pivot].previous, and: pivot)
    }

    /// Moves some numbers directly behind another one, in the given order.
    @usableFromInline
    mutating func move(_ slots: [Int], after pivot: Int) {
        for slot in slots { unlink(slot) }
        insert(slots, between: pivot, and: nodes[pivot].next)
    }

    private mutating func unlink(_ slot: Int) {
        let node = nodes[slot]
        if node.previous >= 0 { nodes[node.previous].next = node.next } else { first = node.next }
        if node.next >= 0 { nodes[node.next].previous = node.previous } else { last = node.previous }
    }

    private mutating func insert(_ slots: [Int], between previous: Int, and next: Int) {
        var previous = previous
        for (index, slot) in slots.enumerated() {
            let label = label(between: previous, and: next, sharedBy: UInt64(slots.count - index))
            nodes[slot] = Node(label: label, previous: previous, next: next)
            if previous >= 0 { nodes[previous].next = slot } else { first = slot }
            if next >= 0 { nodes[next].previous = slot } else { last = slot }
            previous = slot
        }
    }

    /// The first of several labels that share the space between two neighbors.
    private mutating func label(between previous: Int, and next: Int, sharedBy count: UInt64) -> UInt64 {
        if previous < 0, next < 0 { return 1 << 63 }
        while true {
            let low = previous < 0 ? 0 : nodes[previous].label
            let high = next < 0 ? UInt64.max : nodes[next].label
            let space = high - low
            if space > 1 {
                let step = Swift.max(1, space / (count + 1))
                if next < 0 { return low + Swift.min(step, Self.spacing) }
                if previous < 0 { return high - Swift.min(step, Self.spacing) * Swift.min(count, space - 1) }
                return low + step
            }
            spread(around: previous < 0 ? next : previous)
        }
    }

    /// Finds the smallest range of labels around a number that is not too full, and spaces its labels evenly.
    private mutating func spread(around slot: Int) {
        var (start, end) = (slot, slot)
        var count: UInt64 = 1
        // Larger ranges have to be emptier, so that a range does not fill up again soon.
        var capacity = 1.0
        for bits in 1 ... 64 {
            let mask = UInt64.max >> UInt64(64 - bits)
            let low = nodes[slot].label & ~mask
            while nodes[start].previous >= 0, nodes[nodes[start].previous].label >= low {
                start = nodes[start].previous
                count += 1
            }
            while nodes[end].next >= 0, nodes[nodes[end].next].label <= low | mask {
                end = nodes[end].next
                count += 1
            }
            capacity *= 1.5
            let gap = mask / count
            guard bits == 64 || (gap >= 8 && Double(count) <= capacity) else { continue }
            var (label, current) = (low + gap / 2, start)
            for _ in 0 ..< count {
                nodes[current].label = label
                label &+= gap
                current = nodes[current].next
            }
            return
        }
    }
}

extension SlotOrder: BidirectionalCollection {
    @usableFromInline
    struct Index: Hashable, Comparable, Sendable {
        @usableFromInline let slot: Int
        @usableFromInline let label: UInt64

        @inlinable
        init(slot: Int, label: UInt64) {
            self.slot = slot
            self.label = label
        }

        @inlinable
        static func < (lhs: Self, rhs: Self) -> Bool { lhs.label < rhs.label }
    }

    @inlinable
    func index(at slot: Int) -> Index { Index(slot: slot, label: slot < 0 ? .max : nodes[slot].label) }

    @inlinable var startIndex: Index { index(at: first) }
    @inlinable var endIndex: Index { index(at: -1) }
    @inlinable var count: Int { nodes.count }

    @inlinable
    func index(after index: Index) -> Index { self.index(at: nodes[index.slot].next) }

    @inlinable
    func index(before index: Index) -> Index { self.index(at: index.slot < 0 ? last : nodes[index.slot].previous) }

    @inlinable
    subscript(index: Index) -> Int { index.slot }
}
