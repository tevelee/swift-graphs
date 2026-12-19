import Graphs
import Testing

struct NestedCacheProperties {
    @Test func outgoingRowsAndNeighborsSurviveIndependentEviction() {
        everyGraph(SmallGraphs.multi, "nested adjacency") { spec in
            for capacity in [0, 1] {
                for neighborsFirst in [false, true] {
                    let input = SinglePassGraph(spec)
                    let inner = input.memoized(capacity: capacity)
                    let graph = inner.memoized()
                    for vertex in spec.vertices {
                        if neighborsFirst {
                            _ = graph.adjacentVertices(of: vertex)
                        } else {
                            _ = graph.outgoingEdges(of: vertex)
                        }
                    }
                    inner.invalidate()
                    for vertex in spec.vertices.reversed() {
                        let row = spec.arcs.indices.filter { spec.arcs[$0].source == vertex }
                        if graph.adjacentVertices(of: vertex) != row.map({ spec.arcs[$0].target }) { return "neighbors of \(vertex)" }
                        if graph.outgoingEdges(of: vertex) != row { return "edges of \(vertex)" }
                    }
                    if input.reopened { return "reopened a row with inner capacity \(capacity)" }
                }
            }
            return nil
        }
    }

    private enum Change: Equatable {
        case none
        case key(Int)
        case all

        static let cases: [Self] = [.none, .key(0), .key(1), .key(2), .all]
    }

    /// The reference model ages each key independently and stores recency in a simple list.
    /// A read may publish only when its key has the same version it started with.
    private struct Model {
        let capacity: Int?
        var versions = [0, 0, 0]
        var values: [Int: Int] = [:]
        var order: [Int] = []
        var reads = 0

        mutating func apply(_ change: Change) {
            for key in versions.indices where change == .all || change == .key(key) {
                versions[key] += 1
                values[key] = nil
                order.removeAll { $0 == key }
            }
        }

        mutating func read(_ key: Int, onMiss: (inout Model) -> Void = { _ in }) -> Int {
            if let value = values[key] {
                order.removeAll { $0 == key }
                order.append(key)
                return value
            }
            reads += 1
            let value = reads
            let version = versions[key]
            onMiss(&self)
            if versions[key] == version {
                values[key] = value
                order.append(key)
                if let capacity, order.count > capacity { values[order.removeFirst()] = nil }
            }
            return value
        }
    }

    @Test func nestedReadsMatchKeyVersions() {
        for capacity: Int? in [0, 1, 2, 3, nil] {
            for outer in 0 ... 2 {
                for inner in 0 ... 2 {
                    // A recursive refresh of the very same key always starts by invalidating it.
                    for before in Change.cases where outer != inner || before == .key(outer) || before == .all {
                        for during in Change.cases {
                            for after in Change.cases {
                                if !agrees(capacity, outer, inner, before, during, after) {
                                    Issue.record("capacity \(String(describing: capacity)), keys \(outer), \(inner), changes \(before), \(during), \(after)")
                                    return
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func agrees(_ capacity: Int?, _ outer: Int, _ inner: Int, _ before: Change, _ during: Change, _ after: Change) -> Bool {
        let warm = (outer + 1) % 3
        var model = Model(capacity: capacity)
        let first = model.read(warm)
        var nested: Int?
        let expected = model.read(outer) { state in
            state.apply(before)
            nested = state.read(inner) { $0.apply(during) }
            state.apply(after)
        }

        // Include a valid nil key. Each miss returns a unique serial number.
        func key(_ id: Int) -> Int? { id == 0 ? nil : id }
        var reads = 0
        var onMiss: (() -> Void)?
        let map = ComputedPropertyMap { (_: Int?) in
            reads += 1
            let value = reads
            onMiss?()
            return value
        }.memoized(capacity: capacity)
        func apply(_ change: Change) {
            switch change {
                case .none: break
                case .key(let id): map.invalidate(key(id))
                case .all: map.invalidate()
            }
        }
        guard map[key(warm)] == first else { return false }
        var observed: Int?
        onMiss = {
            apply(before)
            onMiss = { apply(during) }
            observed = map[key(inner)]
            apply(after)
        }
        let actual = map[key(outer)]
        onMiss = nil
        guard actual == expected, observed == nested else { return false }
        for id in [outer, inner, warm, 0, 1, 2, 2, 1, 0] {
            if map[key(id)] != model.read(id) { return false }
        }
        return reads == model.reads
    }
}
