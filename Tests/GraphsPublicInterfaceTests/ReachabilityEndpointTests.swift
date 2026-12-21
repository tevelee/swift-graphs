import Graphs
import Testing

struct ReachabilityEndpointTests {
    private final class Vertex: Hashable {
        var hashes = 0
        var lateHashes = 0

        static func == (lhs: Vertex, rhs: Vertex) -> Bool { lhs === rhs }
        func hash(into hasher: inout Hasher) {
            hashes += 1
            if Task.isCancelled { lateHashes += 1 }
            hasher.combine(ObjectIdentifier(self))
        }
    }

    private final class Triangle: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Vertex
        typealias EdgeDescriptor = Int
        let stops = [Vertex(), Vertex(), Vertex()]
        var reads: [Int] = []
        var limit = 0

        func vertices() -> [Vertex] { stops }
        func outgoingEdges(of vertex: Vertex) -> [Int] {
            if vertex === stops[0] { return [0, 1] }
            return vertex === stops[1] ? [2] : []
        }
        func source(of edge: Int) -> Vertex? { stops[edge == 2 ? 1 : 0] }
        func destination(of edge: Int) -> Vertex? {
            reads.append(edge)
            if reads.count == limit { withUnsafeCurrentTask { $0?.cancel() } }
            return stops[edge == 0 ? 1 : 2]
        }
    }

    private struct EmptyTraversal: TraversalAlgorithm {
        typealias Graph = Triangle
        typealias Event = Never

        func traverse(from source: Vertex, in graph: Triangle, observation: AlgorithmObservation<Never>?) -> TraversalResult<Vertex, Int> {
            .init(vertices: [], edges: [])
        }
    }

    @Test func aSingleSourceDoesNotNeedDeduplication() {
        let graph = Triangle()
        let start = graph.stops[0]
        let reached = graph.reachableVertices(from: start, using: EmptyTraversal())
        #expect(reached.isEmpty)
        #expect(start.hashes == 0)
    }

    @Test(arguments: 1 ... 4)
    func interruptedSuccessorsAreNotInserted(limit: Int) async throws {
        try await Task {
            let input = Triangle()
            input.limit = limit
            let graph = try input.withTaskCancellation { $0 }
            let reached = graph.reachableVertices(from: input.stops[0])
            #expect(reached.count == (limit > 3 ? 3 : 0))
            #expect(input.reads == Array([0, 1, 2].prefix(limit)))
            #expect(input.stops.map(\.lateHashes) == [0, 0, 0])
        }.value
    }

    @Test(arguments: 1 ... 4)
    func interruptedOrderChecksDoNotReadRanks(limit: Int) async throws {
        try await Task {
            let input = Triangle()
            input.limit = limit
            let graph = try input.withTaskCancellation { $0 }
            let order = TopologicalSortResult(sortedVertices: input.stops)
            if limit > 3 {
                try order.verify(in: graph)
            } else {
                #expect(throws: CancellationError.self) { try order.verify(in: graph) }
            }
            #expect(input.reads == Array([0, 1, 2].prefix(limit)))
            #expect(input.stops.map(\.lateHashes) == [0, 0, 0])
        }.value
    }

    @Test(arguments: [false, true], 1 ... 4)
    func traversalDoesNotPublishAPrefix(multiple: Bool, limit: Int) async throws {
        try await Task {
            let input = Triangle()
            input.limit = limit
            let graph = try input.withTaskCancellation { $0 }
            let start = input.stops[0]
            let reached =
                multiple
                ? graph.reachableVertices(fromAnyOf: [start], using: .bfs())
                : graph.reachableVertices(from: start, using: .bfs())
            #expect(reached.count == (limit > 3 ? 3 : 0))
            #expect(input.reads == Array([0, 1, 2].prefix(limit)))
            #expect(input.stops.map(\.lateHashes) == [0, 0, 0])
        }.value
    }
}
