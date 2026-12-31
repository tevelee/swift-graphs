import Graphs
import Testing

struct RecordedPathTests {
    private struct Stop: Equatable {
        let index: Int
    }

    private struct Leg {
        let from: Stop
        let to: Stop
    }

    private struct Line: IncidenceGraph {
        typealias VertexDescriptor = Stop
        typealias EdgeDescriptor = Leg

        func outgoingEdges(of vertex: Stop) -> [Leg] { [Leg(from: vertex, to: Stop(index: vertex.index + 1))] }
        func source(of edge: Leg) -> Stop? { edge.from }
        func destination(of edge: Leg) -> Stop? { edge.to }
    }

    private final class Visit: ShortestPathResult {
        let source = Stop(index: 0)
        var reads: [Int] = []
        var cycle: Int?

        func distance(to vertex: Stop) -> Cost<Int> {
            vertex.index < 0 ? .infinite : .finite(vertex.index)
        }

        func predecessorEdge(of vertex: Stop) -> Leg? {
            reads.append(vertex.index)
            guard vertex != source, reads.count <= 256 else { return nil }
            let parent = vertex.index == 1 ? cycle ?? 0 : vertex.index - 1
            return Leg(from: Stop(index: parent), to: vertex)
        }
    }

    private func reader<R: ShortestPathResult, G: IncidenceGraph>(
        _ visit: R,
        in _: G
    ) -> (R.Vertex, G) -> GraphPath<R.Vertex, R.Edge>?
    where R.Vertex: Equatable, R.Vertex == G.VertexDescriptor, R.Edge == G.EdgeDescriptor {
        visit.recordedPath(to:in:)
    }

    @Test func equatableStopsNeedOneReadPerLegAndNoneAtTheRoot() throws {
        let visit = Visit()
        let line = Line()
        let read = reader(visit, in: line)
        #expect(read(Stop(index: -1), line) == nil)
        #expect(read(visit.source, line)?.vertices == [visit.source])
        #expect(visit.reads.isEmpty)
        let path = try #require(read(Stop(index: 64), line))
        #expect(path.vertices.map(\.index) == Array(0 ... 64))
        #expect(path.edges.map(\.to.index) == Array(1 ... 64))
        #expect(visit.reads == Array((1 ... 64).reversed()))
    }

    @Test(arguments: [1, 2, 3, 7, 16, 31, 64])
    func aCycleAfterALongPrefixDoesNotProduceAPath(length: Int) {
        let visit = Visit()
        visit.cycle = length
        #expect(visit.recordedPath(to: Stop(index: 64), in: Line()) == nil)
        #expect(visit.reads.count <= 3 * 64)
    }
}
