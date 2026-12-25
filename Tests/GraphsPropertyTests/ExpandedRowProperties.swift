#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    struct ExpandedRowProperties {
        private final class Row: IncidenceGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let targets = [0, 1, 1, 2, 1]
            var reads = 0

            func source(of edge: Int) -> Int? { 0 }
            func destination(of edge: Int) -> Int? { targets[edge] }
            func outDegree(of vertex: Int) -> Int { vertex == 0 ? targets.count : 0 }
            func outgoingEdges(of vertex: Int) -> [Int] {
                reads += 1
                return reads == 1 && vertex == 0 ? Array(targets.indices) : []
            }
        }

        // Each of five positions can be rejected or lead to either state.
        // Position, rather than endpoint, identifies a parallel occurrence.
        @Test func expandedLookupMatchesEveryTransitionTable() {
            for table in 0 ..< 243 {
                let rule = [1, 3, 9, 27, 81].map { table / $0 % 3 }
                let visible = rule.indices.filter { rule[$0] != 0 }
                for first in 0 ..< 6 {
                    let input = Row()
                    var calls: [Int] = []
                    let view = input.expanded(initialState: 0) { _, edge in
                        calls.append(edge)
                        return rule[edge] == 0 ? nil : rule[edge] - 1
                    }
                    let graph = view.memoized()
                    let start = view.start(at: 0)
                    var count = 0
                    for offset in 0 ..< 6 {
                        let target = (first + offset) % 6
                        let expected = visible.first { input.targets[$0] * 2 + rule[$0] - 1 == target }
                        count = max(count, expected.map { $0 + 1 } ?? rule.count)
                        let match = graph.edge(from: start, to: .init(vertex: target / 2, state: target % 2))
                        guard match?.edge == expected, calls == Array(0 ..< count) else {
                            Issue.record("Table \(rule), first \(first), target \(target), edge \(String(describing: match?.edge)), calls \(calls)")
                            return
                        }
                    }
                    let row = graph.outgoingEdges(of: start)
                    guard row.map(\.edge) == visible, calls == Array(rule.indices), input.reads == 1 else {
                        Issue.record("Table \(rule), first \(first), row \(row), calls \(calls), reads \(input.reads)")
                        return
                    }
                }
            }
        }
    }
#endif
