import Graphs
import Testing

struct UndirectedReadCancellationTests {
    @MainActor
    @Test(arguments: [false, true], [0, 1])
    func cancellingAFilterStopsBothOrientations(memoized: Bool, start: Int) async throws {
        var visited: [Int] = []
        var interrupt = false
        let graph = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges().filterVertices { vertex in
            visited.append(vertex)
            if interrupt && vertex == 0 { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }.undirected()
        let edge = try #require(Array(graph.outgoingEdges(of: start)).first)
        let checked = try graph.withTaskCancellation { $0 }
        let cached = try graph.memoized().withTaskCancellation { $0 }
        func read() -> Int? {
            memoized ? cached.source(of: edge) : checked.source(of: edge)
        }

        visited = []
        interrupt = true
        await Task { @MainActor in
            #expect(read() == nil)
            #expect(Task.isCancelled)
            #expect(visited == [0])
        }.value
        interrupt = false
        visited = []
        #expect(read() == start)
        #expect(visited == [0, 1])
    }

    @Test func enteringTheClosureDoesNotRecheckPairs() throws {
        var reads = 0
        let graph = InlineGraph(edges: [(0, 1)]).indexingIncomingEdges().undirected().filterEdges { _ in
            reads += 1
            return true
        }.undirected()
        let initialReads = reads
        try graph.withTaskCancellation { _ in
            #expect(reads == initialReads)
        }
    }
}
