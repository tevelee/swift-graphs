import Graphs
import Testing

struct LazyBinaryTreeTests {
    @Test func lazinessWithoutHashingAndIndependentIterators() {
        struct Node { let value: Int }
        var expanded: [Int] = []
        let tree = LazyBinaryTree(root: Node(value: 0)) { node in
            expanded.append(node.value)
            return (nil, Node(value: node.value + 1))
        }
        let sequence = tree.inorder()
        #expect(expanded.isEmpty)
        #expect(sequence.prefix(3).map(\.value) == [0, 1, 2])
        #expect(expanded == [0, 1, 2])
        #expect(sequence.prefix(1).map(\.value) == [0])
    }

    @Test func deepLeftSpineIsIterative() {
        let tree = LazyBinaryTree(root: 20_000) { ($0 > 0 ? $0 - 1 : nil, nil) }
        #expect(tree.inorder().elementsEqual(0 ... 20_000))
    }

    @Test func indexingNeverGeneratesChildrenAtTheLimit() throws {
        var expanded: [Int] = []
        let heap = LazyBinaryTree(root: 1) { n in
            expanded.append(n)
            return (left: n * 2, right: n * 2 + 1)
        }
        let tree = heap.indexed(throughDepth: 3)
        #expect(expanded.sorted() == Array(1 ... 7))
        #expect(tree.lowestCommonAncestor(of: 9, and: 11) == 2)
        #expect(tree.rightNeighbor(of: 3) == 7)
        #expect(tree.depth(of: 13) == 3)
        let branch = try #require(tree.subtree(rootedAt: 2))
        #expect(Array(branch.inorder()) == [8, 4, 9, 2, 10, 5, 11])
        #expect(expanded.allSatisfy { $0 < 8 })
    }

    @Test func mirrorSwapsPositionsAndKeepsTheOriginalDescriptors() throws {
        let tree = LazyBinaryTree(root: 0) { n in
            (n == 0 ? 1 : nil, n < 2 ? n + 2 : nil)
        }.indexed()
        let mirror = tree.mirrored()
        #expect(mirror.root == 0)
        #expect(mirror.leftEdge(of: 1) == tree.rightEdge(of: 1))
        #expect(mirror.rightEdge(of: 1) == nil)
        #expect(mirror.parent(of: 3) == 1)
        #expect(Array(mirror.children(of: 0)) == [2, 1])
        #expect(Array(mirror.inorder()) == [2, 0, 3, 1])
        #expect(Array(mirror.mirrored().inorder()) == Array(tree.inorder()))
        #expect(mirror.heights() == tree.heights())
        #expect(try #require(mirror.path(to: 3)).edges == tree.path(to: 3)?.edges)
    }

    @Test func memoizationCachesBothPositionsAndHonorsEviction() {
        var expanded: [Int] = []
        let tree = LazyBinaryTree(root: 1) { n in
            expanded.append(n)
            return (nil, n < 2 ? 2 : nil)
        }.memoized(capacity: 1)
        #expect(tree.leftNeighbor(of: 1) == nil)
        #expect(tree.rightNeighbor(of: 1) == 2)
        #expect(Array(tree.inorder()) == [1, 2])
        #expect(tree.rightNeighbor(of: 1) == 2)
        tree.invalidate()
        #expect(tree.rightNeighbor(of: 1) == 2)
        #expect(expanded == [1, 2, 1, 1])
    }
}
