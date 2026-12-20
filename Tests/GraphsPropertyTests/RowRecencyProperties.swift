import Graphs
import Testing

struct RowRecencyProperties {
    private final class Key: Hashable {
        let id: Int
        var onHash: (() -> Void)?

        init(_ id: Int) { self.id = id }
        static func == (lhs: Key, rhs: Key) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) {
            onHash?()
            hasher.combine(id)
        }
    }

    private final class Rows: BidirectionalGraph {
        typealias VertexDescriptor = Key
        typealias EdgeDescriptor = Key
        var reads: [Int] = []

        func outgoingEdges(of vertex: Key) -> [Key] {
            reads.append(vertex.id)
            return [vertex]
        }
        func incomingEdges(of vertex: Key) -> [Key] { outgoingEdges(of: vertex) }
        func source(of edge: Key) -> Key? { edge }
        func destination(of edge: Key) -> Key? { edge }
    }

    private enum Query: CaseIterable {
        case outgoing, incoming, lookup, reversedLookup
    }

    private struct Access {
        let capacity: Int
        let occupied: Int
        let current: Int
        let nested: Int

        // Fill any free slots, force eviction and probe both keys.
        var probes: [Int] { Array((occupied + 1) ... (capacity + 1)) + [current, nested] }

        func expectedReads(clear: Bool) -> [Int] {
            var reads = Array(0 ..< occupied)
            var order: [Int] = clear ? [] : reads
            func request(_ index: Int) {
                if !order.contains(index) { reads.append(index) }
                order.removeAll { $0 == index }
                order.append(index)
                if order.count > capacity { order.removeFirst() }
            }
            // The callback finishes first. Only a surviving row can
            // become the newest entry when the outer read completes.
            request(nested)
            if !clear, order.contains(current) { request(current) }
            for index in probes { request(index) }
            return reads
        }
    }

    @Test func retainedRowsMatchLastUseAfterNestedReads() {
        for capacity in 1 ... 4 {
            for occupied in 1 ... capacity {
                for current in 0 ..< occupied {
                    for nested in 0 ... occupied {
                        let access = Access(capacity: capacity, occupied: occupied, current: current, nested: nested)
                        guard check(access) else { return }
                    }
                }
            }
        }
    }

    private func check(_ access: Access) -> Bool {
        for clear in [false, true] {
            let expected = access.expectedReads(clear: clear)
            for query in Query.allCases {
                for hash in 1 ... (access.capacity == 1 ? 1 : 2) {
                    let actual = reads(access, query: query, clear: clear, hash: hash)
                    guard actual == expected else {
                        Issue.record("\(access), \(query), hash \(hash), clear \(clear), reads \(String(describing: actual)), expected \(expected)")
                        return false
                    }
                }
            }
        }
        return true
    }

    private func reads(_ access: Access, query: Query, clear: Bool, hash: Int) -> [Int]? {
        let keys = (0 ... access.capacity + 1).map(Key.init)
        let rows = Rows()
        let ordered = rows.orderingOutgoingEdges { $0.id < $1.id }
        let graph = ordered.memoized(capacity: access.capacity)
        let reversed = ordered.reversed().memoized(capacity: access.capacity)
        func read(_ key: Key) -> Key? {
            switch query {
                case .outgoing, .lookup: return graph.outgoingEdges(of: key).first
                case .incoming: return graph.incomingEdges(of: key).first
                case .reversedLookup: return reversed.incomingEdges(of: key).first
            }
        }

        for key in keys.prefix(access.occupied) { _ = read(key) }
        let current = keys[access.current]
        var remaining = hash
        current.onHash = {
            remaining -= 1
            guard remaining == 0 else { return }
            current.onHash = nil
            if clear {
                graph.invalidate()
                reversed.invalidate()
            }
            _ = read(keys[access.nested])
        }
        let result: Key?
        switch query {
            case .outgoing, .incoming: result = read(current)
            case .lookup: result = graph.edge(from: current, to: current)
            case .reversedLookup: result = reversed.edge(from: current, to: current)
        }
        current.onHash = nil
        guard remaining == 0, result == current else { return nil }
        for index in access.probes where read(keys[index]) != keys[index] { return nil }
        return rows.reads
    }
}
