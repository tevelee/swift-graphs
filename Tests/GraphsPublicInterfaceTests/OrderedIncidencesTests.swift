import Graphs
import Testing

@Test func orderingChangesTiesWithoutDroppingEdges() {
    let g = InlineGraph(edges: [(0, 2), (0, 1), (0, 1), (2, 3), (1, 3)])
    let sorted = g.orderingOutgoingEdges { $0.destination < $1.destination }
    #expect(Array(sorted.successors(of: 0)) == [1, 1, 2])
    #expect(sorted.shortestPath(from: 0, to: 3)?.vertices == [0, 1, 3])
    #expect(g.shortestPath(from: 0, to: 3)?.vertices == [0, 2, 3])
    #expect(sorted.outDegree(of: 0) == 3 && sorted.edgeCount == 5 && sorted.vertexCount == 4)
}
