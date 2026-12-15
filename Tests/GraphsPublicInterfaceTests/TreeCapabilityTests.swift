import Graphs
import Testing

struct TreeCapabilityTests {
    /// A forward-only tree whose edges are identified by their destination.
    private struct Star: Tree, TopologicallyOrderedGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let root = 0
        let vertexCount = 4
        var onDestination: (Int) -> Void = { _ in }
        var topologicalOrder: Range<Int> { 0 ..< vertexCount }
        func vertices() -> Range<Int> { topologicalOrder }
        func source(of edge: Int) -> Int? { root }
        func destination(of edge: Int) -> Int? {
            onDestination(edge)
            return edge
        }
        func outgoingEdges(of vertex: Int) -> Range<Int> { vertex == root ? 1 ..< vertexCount : 0 ..< 0 }
        func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
    }

    @Test func childrenAreLazyAndLeafChecksDoNotResolveDestinations() {
        var resolved = [Int]()
        let star = Star(onDestination: { resolved.append($0) })
        let children = star.children(of: star.root)
        #expect(!star.isLeaf(star.root))
        #expect(star.vertices().filter(star.isLeaf) == [1, 2, 3])
        #expect(Array(star.children(of: 1)).isEmpty)
        #expect(resolved.isEmpty)
        var iterator = children.makeIterator()
        let first = iterator.next()
        #expect(first == 1)
        #expect(resolved == [1])
    }

    @Test func cancellableTreesKeepTheirRootAndAnyAvailableOrder() throws {
        let lazy = LazyTree(root: 1) { n in [2 * n, 2 * n + 1] }
        try lazy.withTaskCancellation { tree in
            #expect(tree.root == 1)
            #expect(Array(tree.children(of: tree.root)) == [2, 3])
        }
        try Star().withTaskCancellation { tree in
            #expect(tree.root == 0)
            let leaves = tree.filterVertices { $0 != tree.root }
            #expect(Array(leaves.topologicalOrder) == [1, 2, 3])
        }
    }

    @Test func aForwardOnlyTreeSupportsDownwardTraversalAndFiltering() {
        let star = Star()
        #expect(Array(star.children(of: star.root)) == [1, 2, 3])
        #expect(Array(star.topologicalOrder.reversed()) == [3, 2, 1, 0])
        let leaves = star.filterVertices { $0 != star.root }
        #expect(Array(leaves.topologicalOrder) == [1, 2, 3])
        #expect(leaves.outDegree(of: 1) == 0)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
    extension TreeCapabilityTests {
        @Test func graphFamiliesSupplyOrdersWithoutSorting() {
            let star = StarGraph(n: 3)
            #expect(star.root == star.center)
            #expect(Array(star.reversed().topologicalOrder) == [0, 1, 2, 3])
            #expect(star.parent(of: 1) == 3)
            #expect(star.parent(of: 3) == nil)
            #expect(Array(star.topologicalOrder) == [3, 2, 1, 0])
            let singleton = StarGraph(n: 0)
            #expect(Array(singleton.topologicalOrder) == [0])
            #expect(singleton.isLeaf(singleton.root))
            #expect(!singleton.isLeaf(vertex: singleton.root))
            let pair = StarGraph(n: 1)
            #expect(!pair.isLeaf(pair.root))
            #expect(pair.isLeaf(vertex: pair.root))
            #expect(pair.vertices().filter { pair.isLeaf($0) } == [0])
            #expect(Array(singleton.children(of: singleton.root)).isEmpty)
            #expect(PathGraph(n: 0).topologicalOrder.isEmpty)
            #expect(Array(PathGraph(n: 4).reversed().topologicalOrder) == [3, 2, 1, 0])
        }
    }
#endif
