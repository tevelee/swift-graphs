import Graphs
import Testing

struct BinaryTreeQueryTests {
    private let heap = LazyBinaryTree(root: 1) { n in (n * 2, n * 2 + 1) }

    @Test func positionsRoundTripFromTheCurrentRoot() throws {
        let tree = heap.indexed(throughDepth: 4)
        #expect(heap.descendant(at: [.left, .right, .left]) == 10)
        #expect(tree.positions(to: 1)?.isEmpty == true)
        #expect(tree.descendant(at: []) == 1)
        #expect(tree.positions(to: 10) == [.left, .right, .left])
        #expect(tree.mirrored().positions(to: 10) == [.right, .left, .right])
        for vertex in tree.vertices() {
            let path = try #require(tree.positions(to: vertex))
            #expect(tree.descendant(at: path) == vertex)
        }
        let branch = try #require(tree.subtree(rootedAt: 2))
        #expect(branch.positions(to: 10) == [.right, .left])
        #expect(branch.positions(to: 3) == nil)
        #expect(branch.position(of: SimpleEdge(source: 1, destination: 2)) == nil)
        #expect(branch.descendant(at: [.left, .left, .left, .right]) == nil)
    }

    @Test func pathValuesEncodeTheOriginalPositions() {
        let tree = heap.indexed(throughDepth: 3)
        let codes = tree.pathValues(initial: "") { prefix, edge in
            prefix + (tree.position(of: edge) == .left ? "0" : "1")
        }
        #expect(codes[10] == "010")
        #expect(codes[15] == "111")
        #expect(codes[1]?.isEmpty == true)
    }

    @Test func foldDistinguishesMissingOperandsAndOrder() {
        let tree = heap.indexed(throughDepth: 1)
        let sorted = tree.orderingOutgoingEdges { $0.destination > $1.destination }
        func subtract(_ node: Int, _ left: Int?, _ right: Int?) -> Int {
            node == 1 ? (left ?? 0) - (right ?? 0) : node
        }
        #expect(sorted.subtreeValues(subtract)[1] == -1)
        #expect(sorted.mirrored().subtreeValues(subtract)[1] == 1)
        let cut = tree.filterEdges { $0.destination != 2 }
        #expect(cut.subtreeValues(subtract) == [1: -3, 2: 2, 3: 3])
        #expect(cut.position(of: SimpleEdge(source: 1, destination: 2)) == nil)
        #expect(cut.position(of: SimpleEdge(source: 1, destination: 3)) == .right)
    }

    @Test func foldKeepsOptionalValuesAndPropagatesErrors() {
        enum Stop: Error { case leaf }
        let tree = heap.indexed(throughDepth: 1)
        let values = tree.subtreeValues { node, left, right -> Int? in
            if node == 1, case .some(.none) = left, case .some(.none) = right { return 7 }
            return nil
        }
        #expect(values.count == 3)
        #expect(values[1] == 7)
        #expect(throws: Stop.self) {
            _ = try tree.subtreeValues { node, _, _ -> Int in
                if node == 2 { throw Stop.leaf }
                return node
            }
        }
    }
}
