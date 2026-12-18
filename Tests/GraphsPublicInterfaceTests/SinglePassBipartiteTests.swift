import Graphs
import Testing

struct SinglePassBipartiteTests {
    /// Each verification gets a fresh graph. Reopening its vertex list yields no more vertices.
    private struct Jobs: BipartiteGraph, VertexListGraph, IncidenceGraph {
        let listing = AnyIterator([0, 2, 1, 3].makeIterator())
        let links = [SimpleEdge(source: 0, destination: 2), SimpleEdge(source: 3, destination: 1)]
        var vertexCount: Int { 4 }
        func vertices() -> AnyIterator<Int> { listing }
        func leftPartition() -> Range<Int> { 0 ..< 2 }
        func rightPartition() -> Range<Int> { 2 ..< 4 }
        func partition(of vertex: Int) -> BipartitePartition? {
            if leftPartition().contains(vertex) { return .left }
            return rightPartition().contains(vertex) ? .right : nil
        }

        func outgoingEdges(of vertex: Int) -> [SimpleEdge<Int>] { links.filter { $0.source == vertex } }
        func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
        func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
        @Test func emptyMatchingCannotHideAnAugmentingPath() throws {
            let empty = try #require(MatchingResult(matchingEdges: [], in: Jobs()))
            #expect(throws: VerificationError.augmentingPath) { _ = try empty.verify(in: Jobs()) }
        }

        @Test func bothStrategiesProveMaximumCardinality() throws {
            let input = InlineGraph(edges: [(0, 2), (3, 1)])
            let graph = try #require(input.bipartiteView { $0 < 2 ? .left : .right })
            let unweighted = graph.maximumMatching(using: .hopcroftKarp())
            let weighted = graph.maximumMatching(using: .hungarian(minimizing: .edge { $0.source }))
            for result in [unweighted, weighted] {
                #expect(result.matchingSize == 2)
                let cover = try result.verify(in: Jobs())
                #expect(cover == [0, 1])
            }
        }
    #endif
}
