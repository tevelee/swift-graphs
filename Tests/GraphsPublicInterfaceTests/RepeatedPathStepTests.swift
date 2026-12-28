import Graphs
import Testing

struct RepeatedPathStepTests {
    private final class Roads: VertexListGraph, IncidenceGraph {
        let lanes: Int
        var opened: [Int] = []
        var consumed = 0
        var destinations = 0

        init(lanes: Int) { self.lanes = lanes }

        func outDegree(of vertex: Int) -> Int { vertex == 0 ? lanes + 1 : 2 }
        func vertices() -> Range<Int> { 0 ..< 3 }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            opened.append(vertex)
            var row = (vertex == 0 ? Array((1 ... lanes).reversed()) + [lanes + 1] : [0, -1]).makeIterator()
            return AnyIterator {
                self.consumed += 1
                return row.next()
            }
        }

        func source(of edge: Int) -> Int? { edge == 0 ? 1 : 0 }
        func destination(of edge: Int) -> Int? {
            destinations += 1
            return edge == 0 ? 0 : 1
        }
    }

    @Test func checkEachLaneOnceEvenWhenTheTripRepeats() throws {
        let graph = Roads(lanes: 128)
        let edges = (1 ... graph.lanes).flatMap { [$0, 0, $0, 0] }
        let path = try #require(GraphPath(from: 0, edges: edges, in: graph))
        graph.destinations = 0
        try path.verify(in: graph)
        #expect(graph.destinations == graph.lanes + 1)
        #expect(graph.opened == [0, 1])
        #expect(graph.consumed == graph.lanes + 1)
    }

    @Test func aSingleDepartureStopsAtTheChosenLane() throws {
        let graph = Roads(lanes: 3)
        let path = GraphPath(source: 0, destination: 1, vertices: [0, 1], edges: [2])
        try path.verify(in: graph)
        #expect(graph.opened == [0])
        #expect(graph.consumed == 2)
        #expect(graph.destinations == 1)
    }

    @Test func aMissingLaneCannotBeReplacedByAnotherWithTheSameEndpoints() {
        let graph = Roads(lanes: 3)
        let path = GraphPath(source: 0, destination: 1, vertices: [0, 1, 0, 1], edges: [2, 0, 5])
        #expect(throws: VerificationError.invalidPath) { try path.verify(in: graph) }
        #expect(graph.opened == [0])
    }

    @Test func aLaterUseOfTheSameLaneMustReachTheSameVertex() {
        let graph = Roads(lanes: 1)
        let steps = [1, 0]
        let path = GraphPath(source: 0, destination: 2, vertices: [0] + steps + [2], edges: steps + [1])
        #expect(throws: VerificationError.invalidPath) { try path.verify(in: graph) }
    }
}
