import Graphs
import Testing

struct PathVerificationTests {
    private struct Road: EdgeProtocol, Equatable {
        let source: Int
        let destination: Int
        let lane: Int
    }

    @Test func aParallelRoadCannotReplaceTheChosenOne() throws {
        let chosen = Road(source: 0, destination: 1, lane: 1)
        let other = Road(source: 0, destination: 1, lane: 2)
        var roads = InlineGraph(edges: [chosen, other])
        let path = try #require(GraphPath(from: 0, edges: [chosen], in: roads))
        try path.verify(in: roads)
        roads.remove(edge: chosen)
        #expect(roads.destination(of: chosen) == 1)
        #expect(throws: VerificationError.invalidPath) { try path.verify(in: roads) }
    }

    @Test func zeroStepsStillRequireAListedVertex() throws {
        let graph = InlineGraph<Int, SimpleEdge<Int>>(vertices: [3], edges: [])
        let path = try #require(GraphPath(from: 3, edges: [], in: graph))
        try path.verify(in: graph)
        #expect(throws: VerificationError.invalidPath) { try path.verify(in: InlineGraph<Int, SimpleEdge<Int>>()) }
    }

    @Test func removedStorageDescriptorsCannotWitnessAStep() throws {
        try checkEdits(.ordered())
        #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
            try checkEdits(.coo())
        #endif
    }

    private func checkEdits<Store: EdgeStorage<OrderedVertexStorage.Vertex>>(_ store: Store) throws {
        var graph = AdjacencyList.with(edges: store)
        let a = graph.addVertex()
        let b = graph.addVertex()
        let first = graph.addEdge(from: a, to: b)
        let chosen = try #require(first)
        graph.addEdge(from: a, to: b)
        let path = try #require(GraphPath(from: a, edges: [chosen], in: graph))
        try path.verify(in: graph)
        graph.remove(edge: chosen)
        #expect(throws: VerificationError.invalidPath) { try path.verify(in: graph) }
    }

    private final class Roads: VertexListGraph, IncidenceGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        var rows: [Int] = []
        var consumed: [Int] = []
        var lastDestination = 2
        var listing = AnyIterator([1, 0, 0, 2].makeIterator())
        var vertexCount: Int {
            Issue.record("Counted a single-pass listing")
            return 4
        }
        func vertices() -> AnyIterator<Int> { listing }

        func outDegree(of vertex: Int) -> Int {
            Issue.record("Counted a single-pass row")
            return vertex == 0 ? 3 : 2
        }
        func outgoingEdges(of vertex: Int) -> AnyIterator<Int> {
            rows.append(vertex)
            var edges = (vertex == 0 ? [2, 1, 3] : [0, 4]).makeIterator()
            return AnyIterator {
                guard let edge = edges.next() else { return nil }
                self.consumed.append(edge)
                return edge
            }
        }

        func source(of edge: Int) -> Int? { edge == 0 ? 1 : 0 }
        var cancelOnArrival = false
        func destination(of edge: Int) -> Int? {
            if cancelOnArrival { withUnsafeCurrentTask { $0?.cancel() } }
            return edge == 2 ? lastDestination : edge
        }
    }

    @Test func repeatedVisitsShareOneRowAndLeaveItsSuffixUnread() throws {
        let path = GraphPath(source: 0, destination: 2, vertices: [0, 1, 0, 1, 0, 2], edges: [1, 0, 1, 0, 2])
        let roads = Roads()
        try path.verify(in: roads)
        #expect(roads.rows == [0, 1])
        #expect(roads.consumed == [2, 1, 0])

        let moved = Roads()
        moved.lastDestination = 1
        #expect(throws: VerificationError.invalidPath) { try path.verify(in: moved) }

        let missing = Roads()
        missing.listing = AnyIterator([0, 1, 0].makeIterator())
        #expect(throws: VerificationError.invalidPath) { try path.verify(in: missing) }
        #expect(missing.rows.isEmpty)
    }

    @Test func aLoopCanBeTraversedMoreThanOnce() throws {
        let graph = InlineGraph(edges: [(7, 7)])
        let loop = graph.edges()[0]
        let path = try #require(GraphPath(from: 7, edges: [loop, loop], in: graph))
        try path.verify(in: graph)
    }

    @Test func cancellationTakesPrecedenceOverAnInvalidStep() async throws {
        let path = GraphPath(source: 0, destination: 2, vertices: [0, 2], edges: [2])
        try await Task {
            let roads = Roads()
            roads.lastDestination = 1
            roads.cancelOnArrival = true
            let view = try roads.withTaskCancellation { $0 }
            #expect(throws: CancellationError.self) { try path.verify(in: view) }
            #expect(roads.consumed == [2])
        }.value
        try path.verify(in: Roads())
    }
}
