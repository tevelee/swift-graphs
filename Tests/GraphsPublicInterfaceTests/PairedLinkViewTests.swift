import Graphs
import Testing

struct PairedLinkViewTests {
    private final class Input: BidirectionalGraph, VertexListGraph, EdgeListGraph {
        var rows: [String] = []
        var singlePass = false
        func vertices() -> Range<Int> { 0 ..< 3 }
        func edges() -> Range<Int> { 0 ..< 2 }
        func source(of edge: Int) -> Int? { edge }
        func destination(of edge: Int) -> Int? { edge + 1 }

        func outgoingEdges(of v: Int) -> [Int] {
            if singlePass && rows.contains("out \(v)") { return [] }
            rows.append("out \(v)")
            return v < 2 ? [v] : []
        }

        func incomingEdges(of v: Int) -> [Int] {
            if singlePass && rows.contains("in \(v)") { return [] }
            rows.append("in \(v)")
            return v > 0 ? [v - 1] : []
        }
    }

    private typealias Edge = UndirectedGraphView<Input>.EdgeDescriptor
    private enum Score: VertexProperty { static let defaultValue = 0 }
    private enum Length: EdgeProperty { static let defaultValue = 0 }

    private func check<G: IncidenceGraph<Int, Edge>>(_ graph: G, _ input: Input) throws {
        let forward = Edge(base: 0, flipped: false)
        let reverse = Edge(base: 0, flipped: true)
        let start = try #require(graph.source(of: forward))
        let end = try #require(graph.destination(of: forward))
        input.rows = []
        let selected = graph.retainingEdges([reverse])
        #expect(input.rows.isEmpty)
        #expect(selected.source(of: forward) == start)
        #expect(selected.destination(of: reverse) == start)
        #expect(selected.source(of: Edge(base: 1, flipped: false)) == nil)
        let forest = try #require(MinimumSpanningForest(in: graph, vertices: [0, 1], edges: [forward], totalWeight: 1))
        #expect(input.rows.isEmpty)
        #expect(forest.edge(from: start, to: end) == forward)
        #expect(forest.edge(from: end, to: start) == reverse)
    }

    @Test func pairedViewsRecoverOppositesWithoutOpeningRows() throws {
        let input = Input()
        let links = input.undirected()
        try check(links.reversed(), input)
        try check(links.memoized(), input)
        try check(links.orderingOutgoingEdges { $0.base < $1.base }, input)
        try check(links.indexingIncomingEdges(), input)
        try check(links.withVertexProperty(for: Score.self) { v, _ in v }, input)
        try check(links.withEdgeProperty(for: Length.self) { edge, _ in edge.base }, input)
        try check(links.reversed().memoized().orderingOutgoingEdges { $0.base < $1.base }, input)
        try check(links.induced(by: [0, 1]), input)
        try check(links.retainingEdges([Edge(base: 0, flipped: true)]), input)
        try links.withTaskCancellation { try check($0, input) }
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            try check(#require(links.bipartiteView()), input)
        #endif
    }

    @Test func selectionLeavesTheReverseRowAvailableForTraversal() {
        let input = Input()
        input.singlePass = true
        let reversed = input.undirected().reversed()
        let forward = Edge(base: 0, flipped: false)
        let reverse = Edge(base: 0, flipped: true)
        let selected = reversed.retainingEdges([forward])
        #expect(Array(selected.outgoingEdges(of: 0)) == [reverse])
        #expect(Array(selected.outgoingEdges(of: 1)) == [forward])
    }

    @Test func aSplitPairDoesNotRegainItsHiddenDirection() {
        let input = Input()
        let oneWay = input.undirected().filterEdges { !$0.flipped }.memoized().reversed()
        let forward = Edge(base: 0, flipped: false)
        let reverse = Edge(base: 0, flipped: true)
        let selected = oneWay.retainingEdges([forward])
        #expect(!oneWay.exposesBothIncidences)
        #expect(selected.source(of: forward) == 1)
        #expect(selected.source(of: reverse) == nil)
        #expect(selected.outDegree(of: 0) == 0)
    }
}
