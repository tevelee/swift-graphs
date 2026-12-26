import Graphs
import Testing

struct TreeCapabilityTests {
    /// A forward-only tree whose edges are identified by their destination.
    private struct Star: RootedTree, TopologicallyOrderedGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let root = 0
        let vertexCount = 4
        var onRow: (Int) -> Void = { _ in }
        var onDestination: (Int) -> Void = { _ in }
        var topologicalOrder: Range<Int> { 0 ..< vertexCount }
        func vertices() -> Range<Int> { topologicalOrder }
        func source(of edge: Int) -> Int? { root }
        func destination(of edge: Int) -> Int? {
            onDestination(edge)
            return edge
        }
        func outgoingEdges(of vertex: Int) -> Range<Int> {
            onRow(vertex)
            return vertex == root ? 1 ..< vertexCount : 0 ..< 0
        }
        func outDegree(of vertex: Int) -> Int { outgoingEdges(of: vertex).count }
    }

    @Test func pathSumsAndAncestorsShareTheForwardPass() {
        var rows: [Int] = []
        var resolved: [Int] = []
        var reads: [Int] = []
        let tree = Star(onRow: { rows.append($0) }, onDestination: { resolved.append($0) })
        let sums = tree.pathSumIndex(
            using: tree.edgeMap { edge in
                reads.append(edge)
                return edge
            }
        )
        #expect(sums.sum(from: 1, to: 3) == 4)
        #expect(sums.ancestors.parent(of: 2) == 0)
        #expect(rows == [0, 1, 2, 3])
        #expect(resolved == [1, 2, 3])
        #expect(reads == [1, 2, 3])
    }

    @Test func childrenAreLazyAndLeafChecksDoNotResolveDestinations() {
        var resolved: [Int] = []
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
        try Star().withTaskCancellation { tree in
            #expect(tree.root == 0)
            #expect(Array(tree.children(of: tree.root)) == [1, 2, 3])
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
            let star = StarGraph(leafCount: 3)
            #expect(star.root == star.hub)
            #expect(Array(star.reversed().topologicalOrder) == [0, 1, 2, 3])
            #expect(star.parent(of: 1) == 3)
            #expect(star.parent(of: 3) == nil)
            #expect(Array(star.topologicalOrder) == [3, 2, 1, 0])
            let singleton = StarGraph(leafCount: 0)
            #expect(Array(singleton.topologicalOrder) == [0])
            #expect(singleton.isLeaf(singleton.root))
            #expect(!singleton.isPendant(vertex: singleton.root))
            let pair = StarGraph(leafCount: 1)
            #expect(!pair.isLeaf(pair.root))
            #expect(pair.isPendant(vertex: pair.root))
            #expect(pair.vertices().filter { pair.isLeaf($0) } == [0])
            #expect(Array(singleton.children(of: singleton.root)).isEmpty)
            #expect(PathGraph(vertexCount: 0).topologicalOrder.isEmpty)
            #expect(Array(PathGraph(vertexCount: 4).reversed().topologicalOrder) == [3, 2, 1, 0])
        }
    }
#endif
