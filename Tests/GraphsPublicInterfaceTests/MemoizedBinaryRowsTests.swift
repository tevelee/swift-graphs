import Graphs
import Testing

struct MemoizedBinaryRowsTests {
    enum First: CaseIterable, Sendable { case positions, traversal, lookup }
    private enum Fee: EdgeProperty { static let defaultValue = 0 }

    @Test(arguments: First.allCases)
    func mirroredPositionsTraversalAndLookupShareOneGeneration(_ first: First) {
        var calls: [Int] = []
        let tree = LazyBinaryTree(root: 0) { vertex in
            calls.append(vertex)
            return vertex == 0 ? (1, 2) : (nil, nil)
        }
        let graph = tree.mirrored().withEdgeProperty(for: Fee.self) { edge, _ in edge.destination }.memoized()
        let copy = graph
        switch first {
            case .positions: #expect(graph.rightNeighbor(of: 0) == 1)
            case .traversal: #expect(graph.outDegree(of: 0) == 2)
            case .lookup: #expect(graph.edge(from: 0, to: 2)?.destination == 2)
        }
        #expect(calls == [0])
        #expect(copy.outgoingEdges(of: 0).map(\.destination) == [2, 1])
        #expect(copy.leftNeighbor(of: 0) == 2)
        #expect(copy.rightNeighbor(of: 0) == 1)
        #expect(copy.edge(from: 0, to: 1)?.destination == 1)
        #expect(copy.edge(from: 0, to: 3) == nil)
        #expect(calls == [0])
        graph.invalidate()
        #expect(copy.leftNeighbor(of: 0) == 2)
        #expect(graph.outDegree(of: 0) == 2)
        #expect(calls == [0, 0])
    }

    @Test(arguments: 0 ... 2)
    func positionsAndRowsAgeTogether(capacity: Int) {
        var calls: [Int] = []
        let graph = LazyBinaryTree(root: 0) { vertex in
            calls.append(vertex)
            return vertex < 2 ? (nil, vertex + 1) : (nil, nil)
        }.memoized(capacity: capacity)
        #expect(graph.outDegree(of: 0) == 1)
        #expect(graph.leftEdge(of: 0) == nil)
        #expect(graph.rightNeighbor(of: 0) == 1)
        #expect(calls == (capacity == 0 ? [0, 0, 0] : [0]))
        calls.removeAll()
        #expect(graph.rightNeighbor(of: 1) == 2)
        #expect(graph.outgoingEdges(of: 0).map(\.destination) == [1])
        #expect(graph.outDegree(of: 2) == 0)
        #expect(graph.binaryEdges(of: 2).right == nil)
        #expect(graph.outDegree(of: 1) == 1)
        switch capacity {
            case 0: #expect(calls == [1, 0, 2, 2, 1])
            case 1: #expect(calls == [1, 0, 2, 1])
            default: #expect(calls == [1, 2, 1])
        }
    }
}

extension MemoizedBinaryRowsTests {
    private struct RightFirst: BinaryIncidenceGraph, EdgeLookupGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        func source(of edge: Int) -> Int? { 0 }
        func destination(of edge: Int) -> Int? { 1 }
        func leftEdge(of vertex: Int) -> Int? { vertex == 0 ? 1 : nil }
        func rightEdge(of vertex: Int) -> Int? { vertex == 0 ? 2 : nil }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [2, 1] : [] }
        func outDegree(of vertex: Int) -> Int { vertex == 0 ? 2 : 0 }
        func edge(from source: Int, to destination: Int) -> Int? { source == 0 && destination == 1 ? 1 : nil }
    }

    @Test func customAndSortedRowsKeepTheirOwnOrder() {
        let custom = RightFirst().memoized()
        #expect(custom.leftEdge(of: 0) == 1)
        #expect(custom.outgoingEdges(of: 0) == [2, 1])
        #expect(custom.edge(from: 0, to: 1) == 1)
        let sorted = LazyBinaryTree(root: 0) { $0 == 0 ? (1, 2) : (nil, nil) }
            .mirrored().orderingOutgoingEdges { $0.destination < $1.destination }.memoized()
        #expect(sorted.leftNeighbor(of: 0) == 2)
        #expect(sorted.outgoingEdges(of: 0).map(\.destination) == [1, 2])
    }

    @MainActor
    @Test(arguments: First.allCases)
    func interruptedGenerationDoesNotFillEitherRepresentation(_ first: First) async throws {
        var calls: [Int] = []
        let tree = LazyBinaryTree(root: 0) { vertex in
            calls.append(vertex)
            if calls.count == 1 { withUnsafeCurrentTask { $0?.cancel() } }
            return vertex == 0 ? (1, 2) : (nil, nil)
        }
        let graph = try tree.mirrored().withTaskCancellation { $0.memoized() }
        await Task { @MainActor in
            switch first {
                case .positions: #expect(graph.leftEdge(of: 0) == nil)
                case .traversal: #expect(graph.outgoingEdges(of: 0).isEmpty)
                case .lookup: #expect(graph.edge(from: 0, to: 2) == nil)
            }
        }.value
        #expect(calls == [0])
        #expect(graph.edge(from: 0, to: 2)?.destination == 2)
        #expect(graph.outgoingEdges(of: 0).map(\.destination) == [2, 1])
        #expect(graph.rightNeighbor(of: 0) == 1)
        #expect(calls == [0, 0])
    }
}
