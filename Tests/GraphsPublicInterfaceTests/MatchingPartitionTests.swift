import Graphs
import Testing

struct MatchingPartitionTests {
    private func checkSides<G: BipartiteGraph>(_ graph: G) where G.VertexDescriptor == Int {
        #expect(Set(graph.leftPartition()) == [0, 1])
        #expect(Set(graph.rightPartition()) == [2, 3])
        #expect(graph.partition(of: 0) == .left)
        #expect(graph.partition(of: 1) == .left)
        #expect(graph.partition(of: 2) == .right)
        #expect(graph.partition(of: 3) == .right)
        #expect(graph.partition(of: 4) == nil)
    }

    @Test func preservesDeclaredSidesIncludingIsolatesAndReversedLinks() throws {
        let input = InlineGraph(vertices: 0 ... 3, edges: [(2, 0)])
        let jobs = try #require(input.bipartiteView { $0 < 2 ? .left : .right })
        let selected = try #require(MatchingResult(matchingEdges: Array(input.edges()), in: jobs))
        checkSides(selected)
        let empty = try #require(MatchingResult(matchingEdges: [], in: jobs))
        checkSides(empty)

        #if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
            let repeated = selected.maximumMatching()
            checkSides(repeated)
            #expect(repeated.matchedLeftVertices == [0])
            #expect(repeated.unmatchedRightVertices == [3])
            #expect(selected.maximumMatching(using: .blossom()).matchingSize == 1)
        #endif
    }
}
