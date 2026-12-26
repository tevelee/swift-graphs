import Graphs
import Testing

struct SinglePassCopyTests {
    @Test func copiesBothIncidencesWithoutReplayingTheListing() {
        let input = SinglePassLinks()
        let plain = InlineGraph(input)
        #expect(input.listings == 1)
        #expect(input.rows == [0, 1, 2])
        #expect(Array(plain.vertices()) == [0, 1, 2])
        #expect(plain.edgeCount == 4)
        #expect(Array(plain.successors(of: 1)) == [0, 2])

        let other = SinglePassLinks()
        let weighted = WeightedGraph(other, weight: .unit)
        #expect(other.listings == 1)
        #expect(other.rows == [0, 1, 2])
        #expect(weighted.edgeCount == 4)
        #expect(Array(weighted.successors(of: 1)) == [0, 2])
        #expect(weighted.edges().allSatisfy { weighted[$0] == 1 })
    }

    @Test func copiesIsolatesLoopsAndParallelEdgesInOrder() {
        let input = WeightedGraph(vertices: [3, 1, 2], edges: [(1, 2, 4), (1, 1, 0), (1, 2, 5)])
        let copy = WeightedGraph(input)
        #expect(Array(copy.vertices()) == [3, 1, 2])
        #expect(copy.outgoingEdges(of: 1).map { copy[$0] } == [4, 0, 5])
        #expect(Array(InlineGraph(input).successors(of: 1)) == [2, 1, 2])
    }
}
