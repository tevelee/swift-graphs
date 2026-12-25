import Testing

@testable import Graphs

struct UndirectedEdgeSequenceTests {
    @Test func aReversedEdgeKeepsTheSuppliedDescriptor() throws {
        typealias Roads = WeightedGraph<Int, Int>
        let roads = Roads { (0, 1, 7) }.undirected()
        let reverse = try #require(roads.outgoingEdges(of: 1).first { _ in true })
        #expect(reverse.flipped)

        func check<G: BidirectionalGraph & EdgeListGraph>(_ base: G)
        where G.VertexDescriptor == Int, G.EdgeDescriptor == UndirectedGraphView<Roads>.EdgeDescriptor {
            typealias View = UndirectedGraphView<G>
            let raw = View.EdgeDescriptor(base: reverse, flipped: false)
            #expect(Array(View.Edges(baseEdges: base.edges())) == [raw])
            var iterator = View.Edges.Iterator(baseIterator: base.edges().makeIterator())
            #expect(iterator.next() == raw)
            #expect(iterator.next() == nil)
        }

        check(roads.induced(by: [1, 0]))
        check(roads.filterEdges { $0.flipped })
    }
}
