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

    @Test func interruptedEdgeComparisonDiscardsTheSelectedEndpoint() async throws {
        try await Task {
            let checked = try OneLink().withTaskCancellation { $0 }
            let tree = try #require(checked.searchTree(from: 0, using: .bfs()))
            let edge = Edge(interruptComparison: true)
            #expect(tree.destination(of: edge) == nil)
            #expect(Task.isCancelled)
        }.value
    }

    private final class Fork: BinaryTree, VertexListGraph, EdgeListGraph, BidirectionalGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let root = 0
        var interruptSource: Int?
        var reads: [Int] = []

        func vertices() -> ClosedRange<Int> { 0 ... 2 }
        func edges() -> ClosedRange<Int> { 1 ... 2 }
        func outgoingEdges(of vertex: Int) -> [Int] { vertex == root ? [1, 2] : [] }
        func incomingEdges(of vertex: Int) -> [Int] { vertex == root ? [] : [vertex] }
        func leftEdge(of vertex: Int) -> Int? { vertex == root ? 1 : nil }
        func rightEdge(of vertex: Int) -> Int? { vertex == root ? 2 : nil }

        func source(of edge: Int) -> Int? {
            reads.append(-edge)
            if interruptSource == edge { withUnsafeCurrentTask { $0?.cancel() } }
            return root
        }

        func destination(of edge: Int) -> Int? {
            reads.append(edge)
            return edge
        }
    }

    @Test(arguments: [1, 2])
    func interruptedChildValidationDiscardsBothPositions(_ child: Int) async throws {
        try await Task {
            let input = Fork()
            let checked = try input.withTaskCancellation { $0 }
            let tree = checked.indexed()
            let plain = input.indexed()
            let rooted = try #require(checked.rootedForest())
            let undirected = try input.undirected().withTaskCancellation { $0 }
            let forest = try #require(undirected.forest())
            let component = try #require(forest.tree(containing: 0))
            let edge = try #require(component.edge(from: 0, to: 1))
            input.reads = []
            input.interruptSource = child
            let pair = tree.binaryEdges(of: 0)
            #expect(Task.isCancelled)
            #expect(pair.left == nil && pair.right == nil)
            #expect(input.reads == (child == 1 ? [-1] : [-1, 1, -2]))

            input.reads = []
            #expect(tree.destination(of: 1) == nil)
            #expect(rooted.source(of: 1) == nil)
            #expect(rooted.destination(of: 1) == nil)
            #expect(component.source(of: edge) == nil)
            #expect(component.destination(of: edge) == nil)
            #expect(forest.source(of: edge) == nil)
            #expect(forest.destination(of: edge) == nil)
            #expect(input.reads.isEmpty)
            let ordinary = plain.binaryEdges(of: 0)
            #expect(ordinary.left == 1 && ordinary.right == 2)
        }.value
    }
}

extension BinaryTreeCancellationTests {
    @Test(arguments: [false, true])
    func interruptedNeighborIsNotReturned(mirrored: Bool) async throws {
        try await Task {
            let tree = OneLink(interruptDestination: true)
            let checked = try tree.withTaskCancellation { $0 }
            let child = mirrored ? checked.mirrored().leftNeighbor(of: 0) : checked.rightNeighbor(of: 0)
            #expect(Task.isCancelled)
            #expect(child == nil)
            #expect(tree.rightNeighbor(of: 0) == 1)
            #expect(tree.mirrored().leftNeighbor(of: 0) == 1)
        }.value
    }

    @Test func interruptedChildDoesNotLookUpItsSubtreeValue() async throws {
        struct Vertex: Hashable {
            let id: Int
            func hash(into hasher: inout Hasher) {
                #expect(!Task.isCancelled)
                hasher.combine(id)
            }
        }

        struct Pair: BinaryTree, TopologicallyOrderedGraph {
            typealias VertexDescriptor = Vertex
            typealias EdgeDescriptor = Int
            let root = Vertex(id: 0)
            let child = Vertex(id: 1)
            var topologicalOrder: [Vertex] { [root, child] }
            func vertices() -> [Vertex] { topologicalOrder }
            func outgoingEdges(of vertex: Vertex) -> [Int] { vertex == root ? [1] : [] }
            func leftEdge(of vertex: Vertex) -> Int? { vertex == root ? 1 : nil }
            func rightEdge(of vertex: Vertex) -> Int? { nil }
            func source(of edge: Int) -> Vertex? { root }
            func destination(of edge: Int) -> Vertex? {
                withUnsafeCurrentTask { $0?.cancel() }
                return child
            }
        }

        try await Task {
            let checked = try Pair().withTaskCancellation { $0 }
            let totals = checked.subtreeValues { _, _, _ in 1 }
            #expect(Task.isCancelled)
            #expect(totals.isEmpty)
        }.value
    }
}
