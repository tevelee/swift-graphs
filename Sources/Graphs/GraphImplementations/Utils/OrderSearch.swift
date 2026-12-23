/// One half of the search that ``AcyclicGraph`` runs when an edge points against its order.
///
/// It looks at vertices in the order of their distance from the start, and follows one edge at a time.
@usableFromInline
struct OrderSearch {
    @usableFromInline
    struct Stop {
        @usableFromInline let slot: Int
        let distance: UInt64
        let edgeCount: Int
        /// The edge to follow next.
        @usableFromInline var edge = 0
    }

    private let isBackward: Bool
    @usableFromInline var visited: Set<Int> = []
    // A binary heap: each stop is at least as near as its children. Core does not link a heap.
    private var waiting: [Stop] = []
    /// The nearest vertex with edges left to follow.
    @usableFromInline var current: Stop?

    @usableFromInline
    init(from slot: Int, in order: SlotOrder, edgeCount: Int, isBackward: Bool) {
        self.isBackward = isBackward
        visited = [slot]
        if edgeCount > 0 { current = stop(at: slot, in: order, edgeCount: edgeCount) }
    }

    private func stop(at slot: Int, in order: SlotOrder, edgeCount: Int) -> Stop {
        let label = order.nodes[slot].label
        return Stop(slot: slot, distance: isBackward ? ~label : label, edgeCount: edgeCount)
    }

    /// Records the vertex at the other end of the current edge, and goes on to the next edge.
    @usableFromInline
    mutating func visit(_ slot: Int, in order: SlotOrder, edgeCount: Int) {
        if visited.insert(slot).inserted, edgeCount > 0 {
            insert(stop(at: slot, in: order, edgeCount: edgeCount))
        }
        guard var stop = current else { return }
        stop.edge += 1
        current = stop.edge < stop.edgeCount ? stop : removeNearest()
    }

    private mutating func insert(_ stop: Stop) {
        var index = waiting.count
        waiting.append(stop)
        while index > 0, stop.distance < waiting[(index - 1) / 2].distance {
            waiting[index] = waiting[(index - 1) / 2]
            index = (index - 1) / 2
        }
        waiting[index] = stop
    }

    private mutating func removeNearest() -> Stop? {
        guard let last = waiting.popLast() else { return nil }
        guard let nearest = waiting.first else { return last }
        var index = 0
        while true {
            var child = 2 * index + 1
            if child + 1 < waiting.count, waiting[child + 1].distance < waiting[child].distance { child += 1 }
            guard child < waiting.count, waiting[child].distance < last.distance else { break }
            waiting[index] = waiting[child]
            index = child
        }
        waiting[index] = last
        return nearest
    }
}

/// The vertices that have to move before a new edge points forward.
@usableFromInline
struct OrderChange {
    private var slots: [Int] = []
    private var pivot = -1
    private var isBehind = false

    /// No vertex has to move.
    @usableFromInline
    init() {}

    /// Works out the moves from two searches that did not meet: ahead of the destination and behind the source.
    ///
    /// A vertex on the way out of the destination has to end up behind the source. It can stay if the search did not need all of
    /// its edges, because the source and what leads to it then move in front of it.
    @usableFromInline
    init(ahead: OrderSearch, behind: OrderSearch, source: Int, in order: SlotOrder) {
        pivot = source
        isBehind = true
        if let stop = ahead.current, order.isBefore(stop.slot, source) {
            pivot = stop.slot
            isBehind = false
        }
        let pivot = pivot
        let early = ahead.visited.filter { order.isBefore($0, pivot) }.sorted(by: order.isBefore)
        slots = early
        if !isBehind { slots = behind.visited.filter { order.isBefore(pivot, $0) }.sorted(by: order.isBefore) + early }
    }

    @usableFromInline
    func apply(to order: inout SlotOrder) {
        guard !slots.isEmpty else { return }
        if isBehind { order.move(slots, after: pivot) } else { order.move(slots, before: pivot) }
    }
}
