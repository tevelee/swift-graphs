import Graphs
import Testing

struct BinaryTreeCancellationTests {
    private struct Edge: Equatable {
        let interruptComparison: Bool

        static func == (lhs: Self, rhs: Self) -> Bool {
            if lhs.interruptComparison || rhs.interruptComparison { withUnsafeCurrentTask { $0?.cancel() } }
            return true
        }
    }

    private struct OneLink: BinaryTree, TopologicallyOrderedGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Edge
        let root = 0
        let topologicalOrder = 0 ... 1
        var interruptDestination = false
        var interruptPair = false
        func vertices() -> ClosedRange<Int> { topologicalOrder }
        func source(of edge: Edge) -> Int? { root }
        func destination(of edge: Edge) -> Int? {
            if interruptDestination { withUnsafeCurrentTask { $0?.cancel() } }
            return 1
        }
        func outgoingEdges(of vertex: Int) -> [Edge] { [rightEdge(of: vertex)].compactMap { $0 } }
        func leftEdge(of vertex: Int) -> Edge? { nil }
        func rightEdge(of vertex: Int) -> Edge? {
            if interruptPair && vertex == root { withUnsafeCurrentTask { $0?.cancel() } }
            return vertex == root ? Edge(interruptComparison: false) : nil
        }
    }

    @Test func interruptedRightEndpointDoesNotEmitParent() async throws {
        try await Task {
            let tree = OneLink(interruptDestination: true)
            let checked = try tree.withTaskCancellation { $0 }
            #expect(Array(checked.inorder()).isEmpty)
            #expect(Task.isCancelled)
            #expect(Array(tree.inorder()) == [0, 1])
        }.value
    }

    @Test func interruptedPositionComparison() async throws {
        try await Task {
            let checked = try OneLink().withTaskCancellation { $0 }
            let edge = Edge(interruptComparison: true)
            #expect(checked.position(of: edge) == nil)
            #expect(Task.isCancelled)
        }.value
    }

    @Test func interruptedEndOfPathDoesNotSelectVertex() async throws {
        try await Task {
            let checked = try OneLink().withTaskCancellation { $0 }
            let positions = AnyIterator<BinaryChildPosition> {
                withUnsafeCurrentTask { $0?.cancel() }
                return nil
            }
            #expect(checked.descendant(at: positions) == nil)
            #expect(Task.isCancelled)
        }.value
    }

    @Test(arguments: [true, false])
    func interruptedFold(interruptPair: Bool) async throws {
        try await Task {
            let checked = try OneLink(interruptPair: interruptPair).withTaskCancellation { $0 }
            var calls: [Int] = []
            let totals = checked.subtreeValues { vertex, _, _ in
                calls.append(vertex)
                if vertex == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                return 1
            }
            #expect(Task.isCancelled)
            #expect(totals.isEmpty)
            #expect(calls == (interruptPair ? [1] : [1, 0]))
        }.value
    }
}
