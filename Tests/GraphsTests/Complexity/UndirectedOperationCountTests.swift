import Graphs
import Testing

struct UndirectedOperationCountTests {
    // The undirected view emits the outgoing half first. A prefix ending
    // there should never invoke the incoming provider.
    @Test(arguments: [1, 16, 128])
    func discoveryOnlyRequestsTheFirstHalf(size: Int) {
        let graph = GraphFamily.star.make(size: size).graph
        let view = graph.undirected()
        #expect(view.unweightedDistance(from: 0, to: 1) == 1)
        #expect(graph.rows == [0] && graph.edgePulls == 1)
        #expect(graph.incomingRows.isEmpty)
        #expect(graph.localOnly)
    }

    @Test(arguments: [1, 16, 128])
    func eachHalfFinishesOnceEvenThroughReversal(size: Int) {
        let graph = GraphFamily.parallel.make(size: size).graph
        let view = graph.reversed().undirected()
        let edges = Array(view.incomingEdges(of: 0))
        #expect(edges.map(\.base) == Array(0 ..< size))
        #expect(edges.allSatisfy { view.source(of: $0) == 1 && view.destination(of: $0) == 0 })
        #expect(graph.rows == [0] && graph.incomingRows == [0])
        #expect(graph.incomingSequences.first?.pulls == 1)
        #expect(graph.sequences.first?.consumedOnce == true)
    }
}
