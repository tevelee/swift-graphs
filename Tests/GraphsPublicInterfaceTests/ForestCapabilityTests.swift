import Graphs
import Testing

struct ForestCapabilityTests {
    private func count<F: Forest & VertexListGraph & EdgeListGraph>(_ forest: F) -> Int { forest.treeCount }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRAPH_FAMILIES
        @Test func anEmptyPathCanBeAForestWithoutInventingARoot() {
            let empty = PathGraph(vertexCount: 0)
            #expect(empty.treeCount == 0 && Array(empty.roots()).isEmpty)
            let path = PathGraph(vertexCount: 4)
            #expect(Array(path.roots()) == [0] && path.heights()[0] == 3)
        }
    #endif

    @Test func cuttingAnEdgeKeepsTheRemainingBranches() {
        let tree = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 2)
        let forest = tree.filterEdges { $0.destination != 2 }
        #expect(count(tree) == 1 && count(forest) == 2)
        #expect(Array(forest.roots()) == [1, 2])
        #expect(forest.parent(of: 2) == nil)
        #expect(Array(forest.children(of: 1)) == [3])
        #expect(forest.heights() == [1: 2, 2: 1, 3: 1, 4: 0, 5: 0, 6: 0, 7: 0])
        let sizes = forest.subtreeValues(initial: { _ in 1 }, combining: { total, _, size in total += size })
        #expect(sizes[1] == 4 && sizes[2] == 3)
        let index = forest.ancestorIndex()
        #expect(index.lowestCommonAncestor(of: 4, and: 5) == 2)
        #expect(index.ancestor(of: 4, steps: 2) == nil)
        for a in [2, 4, 5] {
            for b in [1, 3, 6, 7] {
                #expect(index.lowestCommonAncestor(of: a, and: b) == nil)
                #expect(index.distance(from: b, to: a) == nil)
            }
        }
        #expect(count(forest.undirected()) == 2)
    }

    @Test func removingTheRootCanLeaveOnlyIsolatesOrNothing() {
        let tree = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 2)
        let leaves = tree.induced(by: [7, 4, 6])
        #expect(Array(leaves.roots()) == [7, 4, 6])
        #expect(leaves.treeCount == 3 && leaves.heights()[4] == 0)
        #expect(leaves.ancestorIndex().distance(from: 4, to: 7) == nil)
        let empty = tree.filterVertices { _ in false }
        #expect(empty.treeCount == 0 && empty.heights().isEmpty)
        #expect(empty.ancestorIndex().lowestCommonAncestor(of: 1, and: 1) == nil)
    }
}

extension ForestCapabilityTests {
    private func requireTree<T: Tree>(_ tree: T) {}
    private func requireRoots<F: RootedForest>(_ forest: F) {}

    private func checkHierarchy<T: RootedTree>(_ tree: T) -> T.VertexDescriptor {
        requireTree(tree)
        requireRoots(tree)
        return tree.root
    }

    @Test func connectivityAndRootingAreIndependentGuarantees() throws {
        let binary = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }
        #expect(checkHierarchy(binary) == 1)
        let hierarchy: IndexedRootedTree = binary.indexed(throughDepth: 2)
        #expect(checkHierarchy(hierarchy) == 1)
        let network = hierarchy.undirected()
        requireTree(network)
        try network.withTaskCancellation { requireTree($0) }
        let rerooted = try #require(network.rooted(at: 3))
        #expect(checkHierarchy(rerooted) == 3)
        #expect(rerooted.parent(of: 1) == 3)
        let cut = hierarchy.filterEdges { $0.destination != 2 }
        requireRoots(cut)
        #expect(count(cut) == 2)
    }
}
