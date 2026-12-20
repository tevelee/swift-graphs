import Graphs
import Testing

struct NestedLookupProperties {
    private final class Row: BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let targets: [Int]
        var openings = 0
        var reads: [Int] = []
        var onRead: ((Int) -> Void)?

        init(_ targets: [Int]) { self.targets = targets }

        func outgoingEdges(of vertex: Int) -> [Int] {
            openings += 1
            return vertex == 0 ? Array(targets.indices) : []
        }

        func incomingEdges(of vertex: Int) -> [Int] {
            targets.indices.filter { targets[$0] == vertex }
        }

        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? {
            reads.append(edge)
            onRead?(edge)
            return targets[edge]
        }
    }

    // Every five-edge row over three destinations. Destination 4 always misses.
    @Test func nestedQueriesRetainTheUnionOfBothPrefixes() {
        for mask in 0 ..< 243 {
            let input = Row([1, 3, 9, 27, 81].map { mask / $0 % 3 + 1 })
            let ordered = input.orderingOutgoingEdges(by: <)
            guard check(ordered, input: input, reversed: false),
                check(ordered.reversed(), input: input, reversed: true)
            else { return }
        }
    }

    private func check<G: BidirectionalGraph & EdgeLookupGraph>(_ view: G, input: Row, reversed: Bool) -> Bool
    where G.VertexDescriptor == Int, G.EdgeDescriptor == Int {
        let graph = view.memoized(capacity: 1)
        func lookup(_ target: Int) -> Int? {
            graph.edge(from: reversed ? target : 0, to: reversed ? 0 : target)
        }

        for outer in 1 ... 4 {
            let first = input.targets.firstIndex(of: outer)
            let outerEnd = first ?? input.targets.count - 1
            for inner in 1 ... 4 {
                let second = input.targets.firstIndex(of: inner)
                let innerEnd = second ?? input.targets.count - 1
                for trigger in 0 ... outerEnd {
                    graph.invalidate()
                    input.reads = []
                    input.openings = 0
                    var nested: Int?
                    input.onRead = { edge in
                        guard edge == trigger else { return }
                        input.onRead = nil
                        nested = lookup(inner)
                    }

                    // Only the edge still being resolved can be read twice.
                    var expected = Array(0 ... max(outerEnd, innerEnd))
                    if innerEnd >= trigger { expected.insert(trigger, at: trigger) }
                    let result = lookup(outer)
                    let fired = input.onRead == nil
                    input.onRead = nil
                    guard fired, result == first, nested == second, input.reads == expected,
                        lookup(outer) == first, lookup(inner) == second, input.reads == expected, input.openings == 1
                    else {
                        let query = "Row \(input.targets), reversed \(reversed), outer \(outer), inner \(inner), trigger \(trigger)"
                        Issue.record("\(query), \(String(describing: result)), \(String(describing: nested)), reads \(input.reads), expected \(expected)")
                        return false
                    }
                }
            }
        }
        return true
    }
}
