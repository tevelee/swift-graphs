import Graphs
import Testing

struct QuotientStorageTests {
    private final class Buffer {
        var destinations: [Int] = []
    }

    @Test func crossingEdgeReductionDoesNotCopyTheAccumulatedValue() throws {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 3), (0, 4)])
        let groups = VertexPartition(groups: [[0], [1, 2, 3, 4]])
        var copies = 0
        let quotient = graph.quotient(by: groups, initialEdgeValue: Buffer()) { buffer, edge in
            if !isKnownUniquelyReferenced(&buffer) {
                let copy = Buffer()
                copy.destinations = buffer.destinations
                buffer = copy
                copies += 1
            }
            buffer.destinations.append(edge.destination)
        }
        let edge = try #require(quotient.edges().first)
        #expect(quotient[edge].destinations == graph.outgoingEdges(of: 0).map(\.destination))
        #expect(copies == 0)
    }
}
