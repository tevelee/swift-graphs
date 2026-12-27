import Graphs
import Testing

struct ParentCancellationTests {
    private final class Chain: RootedForest, BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int

        var rows: [Int] = []
        var sources: [Int] = []
        let limit: Int

        init(cancelAt limit: Int) { self.limit = limit }

        func outgoingEdges(of vertex: Int) -> [Int] { vertex < 3 ? [vertex + 1] : [] }

        func incomingEdges(of vertex: Int) -> [Int] {
            rows.append(vertex)
            return vertex > 0 ? [vertex] : []
        }

        func source(of edge: Int) -> Int? {
            sources.append(edge)
            if sources.count == limit { withUnsafeCurrentTask { $0?.cancel() } }
            return edge - 1
        }

        func destination(of edge: Int) -> Int? { edge }
    }

    @Test func interruptedParentLookupReturnsNil() async throws {
        try await Task {
            let chain = Chain(cancelAt: 1)
            let graph = try chain.withTaskCancellation { $0 }
            #expect(graph.parent(of: 3) == nil)
            #expect(chain.rows == [3])
            #expect(chain.sources == [3])
            #expect(chain.parent(of: 3) == 2)
        }.value
    }

    @Test(arguments: 1 ... 4)
    func ancestorsKeepOnlyCompletedSteps(cancelAt limit: Int) async throws {
        try await Task {
            let chain = Chain(cancelAt: limit)
            let graph = try chain.withTaskCancellation { $0 }
            let ancestors = graph.ancestors(of: 3)
            #expect(chain.rows.isEmpty)
            #expect(Array(ancestors) == Array([2, 1, 0].prefix(limit - 1)))
            #expect(chain.rows == Array([3, 2, 1, 0].prefix(limit)))
            #expect(chain.sources == Array([3, 2, 1].prefix(limit)))
        }.value
    }
}
