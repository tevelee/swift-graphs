import Graphs
import Testing

struct CentralityLeaderTests {
    private final class Vertex: Hashable {
        var hashes = 0

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            hashes += 1
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @Test func aSingleLeaderReadStopsAtTheFirstMaximum() {
        let vertices = (0 ..< 128).map { _ in Vertex() }
        var values = Dictionary(uniqueKeysWithValues: vertices.map { ($0, -2.0) })
        values[vertices[3]] = -1
        values[vertices[90]] = -1
        for vertex in vertices { vertex.hashes = 0 }
        let result = CentralityResult(values: values, vertices: vertices)
        #expect(vertices.allSatisfy { $0.hashes == 0 })
        #expect(result.mostCentralVertex() === vertices[3])
        #expect(vertices.dropFirst(4).allSatisfy { $0.hashes == 0 })
    }

    @Test func rawScoresBreakTiesIntroducedByNormalization() {
        let result = CentralityResult(values: [0: 1.0, 1: 2.0, 2: -Double.greatestFiniteMagnitude], vertices: [0, 1, 2])
        #expect(result.normalizedValues[0] == result.normalizedValues[1])
        #expect(result.mostCentralVertex() == 1)
    }

    @Test func aNilVertexIsDistinctFromAnEmptyRanking() {
        let scores = CentralityResult<Int?>(values: [nil: 0, 1: 0], vertices: [nil, 1])
        #expect(scores.mostCentralVertex() == .some(nil))
        #expect(CentralityResult<Int?>(values: [:]).mostCentralVertex() == nil)
        #expect(CentralityResult<Int?>.incomplete.mostCentralVertex() == nil)
    }
}
