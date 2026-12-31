import Graphs
import Testing

struct ChainedFilterProperties {
    @Test func chainedFiltersPreserveEachVisibleOccurrence() {
        let input = WeightedGraph<Int, Int> {
            (0, 1, 0)
            (0, 1, 1)
            (1, 0, 2)
            (1, 1, 3)
            (2, 0, 4)
        }
        let ends = [(0, 1), (0, 1), (1, 0), (1, 1), (2, 0)]
        let edges = Array(input.edges())
        for first in 0 ..< 8 {
            for last in 0 ..< 8 {
                for mask in 0 ..< 32 {
                    func contains(_ bits: Int, _ index: Int) -> Bool { bits & (1 << index) != 0 }
                    func inside(_ vertices: Int, _ id: Int) -> Bool {
                        contains(vertices, ends[id].0) && contains(vertices, ends[id].1)
                    }
                    func visible(_ id: Int) -> Bool { inside(first & last, id) && contains(mask, id) }
                    var checks = 0
                    var sawHidden = false
                    let view = input.filterVertices { vertex in
                        checks += 1
                        return contains(first, vertex)
                    }.filterEdges { edge in
                        let id = input[edge]
                        if !inside(first, id) { sawHidden = true }
                        return contains(mask, id)
                    }.filtered(includeVertex: { $0 == 2 || contains(last, $0) }, includeEdge: nil)
                        .filterVertices { $0 != 2 || contains(last, $0) }
                    let listed = view.edges().map { input[$0] }
                    let expected = edges.map { input[$0] }.filter(visible)
                    let context = "Vertex masks \(first), \(last), edge mask \(mask)"
                    guard listed == expected, checks <= 2 * edges.count else {
                        Issue.record("\(context), listed \(listed), expected \(expected), vertex checks \(checks)")
                        return
                    }
                    let saved = view.memoized()
                    for v in 0 ..< 3 {
                        let outgoing = input.outgoingEdges(of: v).map { input[$0] }.filter(visible)
                        let incoming = input.incomingEdges(of: v).map { input[$0] }.filter(visible)
                        guard saved.outgoingEdges(of: v).map({ input[$0] }) == outgoing,
                            saved.incomingEdges(of: v).map({ input[$0] }) == incoming, !sawHidden
                        else {
                            Issue.record("\(context), wrong row at \(v) or checked a hidden edge")
                            return
                        }
                    }
                }
            }
        }
    }
}
