import Graphs
import Testing

struct RowRecencyProperties {
    private final class Key: Hashable {
        let id: Int
        var onHash: (() -> Void)?
        var onMatch: (() -> Void)?

        init(_ id: Int) { self.id = id }
        static func == (lhs: Key, rhs: Key) -> Bool {
            guard lhs.id == rhs.id else { return false }
            lhs.onMatch?()
            return true
        }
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

    private enum Callback {
        case hash, match
    }

    private enum Query: CaseIterable {
        case outgoing, incoming, lookup, reversedLookup

        // A lookup also compares the endpoint after the hit has finished.
        // Only traversals isolate key comparisons inside the hit.
        var callbacks: [Callback] {
            switch self {
                case .outgoing, .incoming: return [.hash, .match]
                case .lookup, .reversedLookup: return [.hash]
            }
        }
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

    @Test func incidenceRowsShareOneEvictionOrder() {
        let keys = (0 ..< 3).map(Key.init)
        // Each digit selects one of two directions on one of three vertices.
        // Five reads can fill both rows, touch another vertex, evict and probe.
        for capacity in 1 ... 2 {
            for trace in 0 ..< 6 * 6 * 6 * 6 * 6 {
                let rows = Rows()
                let graph = rows.memoized(capacity: capacity)
                var order: [Int] = []
                var loaded: [Set<Int>] = [[], [], []]
                var expected: [Int] = []
                var digits = trace
                for _ in 0 ..< 5 {
                    let vertex = digits % 6 / 2
                    let direction = digits % 2
                    digits /= 6
                    order.removeAll { $0 == vertex }
                    order.append(vertex)
                    if order.count > capacity { loaded[order.removeFirst()].removeAll() }
                    if loaded[vertex].insert(direction).inserted { expected.append(vertex) }

                    let key = keys[vertex]
                    let edges = direction == 0 ? graph.outgoingEdges(of: key) : graph.incomingEdges(of: key)
                    guard edges == [key], rows.reads == expected else {
                        Issue.record("Capacity \(capacity), trace \(trace), read \(rows.reads), expected \(expected)")
                        return
                    }
                }
            }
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
        for query in Query.allCases {
            for callback in query.callbacks {
                // A lone key may need fewer probes than a full cache.
                guard let control = run(access, query: query, callback: callback, site: nil, clear: false),
                    control.calls > 0, control.reads == Array(0 ..< access.occupied)
                else {
                    Issue.record("\(access), \(query), missing hit or \(callback) callback")
                    return false
                }
                for clear in [false, true] {
                    let expected = access.expectedReads(clear: clear)
                    for site in 1 ... control.calls {
                        let actual = run(access, query: query, callback: callback, site: site, clear: clear)
                        guard actual?.calls == site, actual?.reads == expected else {
                            Issue.record("\(access), \(query), \(callback) \(site), clear \(clear), got \(String(describing: actual)), expected \(expected)")
                            return false
                        }
                    }
                }
            }
        }
        return true
    }

    private func run(
        _ access: Access,
        query: Query,
        callback: Callback,
        site: Int?,
        clear: Bool
    ) -> (calls: Int, reads: [Int])? {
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
        var calls = 0
        func observe() {
            calls += 1
            guard calls == site else { return }
            current.onHash = nil
            current.onMatch = nil
            if clear {
                graph.invalidate()
                reversed.invalidate()
            }
            _ = read(keys[access.nested])
        }
        switch callback {
            case .hash: current.onHash = observe
            case .match: current.onMatch = observe
        }
        let result: Key?
        switch query {
            case .outgoing, .incoming: result = read(current)
            case .lookup: result = graph.edge(from: current, to: current)
            case .reversedLookup: result = reversed.edge(from: current, to: current)
        }
        current.onHash = nil
        current.onMatch = nil
        guard result == current else { return nil }
        if site == nil { return (calls, rows.reads) }
        for index in access.probes where read(keys[index]) != keys[index] { return nil }
        return (calls, rows.reads)
    }
}
