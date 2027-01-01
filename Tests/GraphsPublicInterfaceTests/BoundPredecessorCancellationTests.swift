import Graphs
import Testing

struct BoundPredecessorCancellationTests {
    private final class Vertex: Hashable {
        var lateHashes = 0

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            if Task.isCancelled { lateHashes += 1 }
            hasher.combine(ObjectIdentifier(self))
        }
    }

    private final class Chain: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Vertex
        typealias EdgeDescriptor = Int
        let stops = [Vertex(), Vertex(), Vertex()]
        var listings = 0
        var rows = 0
        var reads: [String] = []
        var limit = 0

        func vertices() -> [Vertex] {
            listings += 1
            return stops
        }
        func outgoingEdges(of vertex: Vertex) -> [Int] {
            rows += 1
            guard let index = stops.firstIndex(of: vertex), index + 1 < stops.count else { return [] }
            return [index]
        }
        func source(of edge: Int) -> Vertex? {
            record("source \(edge)")
            return stops[edge]
        }
        func destination(of edge: Int) -> Vertex? {
            record("destination \(edge)")
            return stops[edge + 1]
        }
        private func record(_ read: String) {
            reads.append(read)
            if reads.count == limit { withUnsafeCurrentTask { $0?.cancel() } }
        }
    }

    enum Projection: CaseIterable {
        case tree, graph
    }

    @Test(arguments: Projection.allCases, 0 ... 5)
    func boundRowsStopAtTheInterruptedEndpoint(_ projection: Projection, limit: Int) async throws {
        try await Task {
            let input = Chain()
            let stops = input.stops
            let saved = SingleSourceShortestPaths<Vertex, Int, Int>(
                source: stops[0],
                distances: [stops[0]: .finite(0), stops[1]: .finite(1), stops[2]: .finite(2)],
                predecessors: [stops[1]: 0, stops[2]: 1],
                hasNegativeCycle: false
            )
            let bound = BoundPaths(graph: try input.withTaskCancellation { $0 }, paths: saved)
            input.limit = limit
            if limit == 0 { withUnsafeCurrentTask { $0?.cancel() } }
            let count: Int?
            switch projection {
                case .tree: count = bound.tree()?.vertexCount
                case .graph: count = bound.makePredecessorGraph()?.vertexCount
            }
            let reads = ["destination 0", "source 0", "destination 1", "source 1"]
            #expect(count == (limit > reads.count ? 3 : nil))
            #expect(input.reads == Array(reads.prefix(limit)))
            #expect(input.listings == (limit == 0 ? 0 : 1))
            #expect(input.rows == 0)
            #expect(stops.map(\.lateHashes) == [0, 0, 0])
        }.value
    }
}
