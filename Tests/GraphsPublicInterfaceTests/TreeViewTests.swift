import Graphs
import Testing

struct TreeViewTests {
    private enum Level: VertexProperty { static let defaultValue = 0 }
    private enum Length: EdgeProperty { static let defaultValue = 0 }

    @Test func cachingAnInfiniteHierarchyKeepsItsRootAndReadsOnlyDemandedRows() {
        var requests: [Int] = []
        let tree = LazyTree(root: 1) { vertex in
            requests.append(vertex)
            return [2 * vertex, 2 * vertex + 1]
        }.memoized()
        #expect(tree.root == 1 && requests.isEmpty)
        #expect(Array(tree.children(of: 1)) == [2, 3])
        #expect(tree.indexed(throughDepth: 2).vertexCount == 7)
        #expect(requests == [1, 2, 3])
    }

    @Test func orderingChildrenChangesFoldOrderAndPreservesTheSuppliedTopologicalOrder() throws {
        let tree = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 3)
        let branch = try #require(tree.subtree(rootedAt: 3))
        let view = branch.withVertexProperty(for: Level.self) { vertex, base in base.depth(of: vertex)! }
            .withEdgeProperty(for: Length.self) { edge, _ in edge.destination }
            .orderingOutgoingEdges { $0.destination > $1.destination }
            .memoized()
        #expect(view.root == 3 && view.parent(of: 3) == nil)
        #expect(view.topologicalOrder.startIndex == branch.topologicalOrder.startIndex)
        #expect(view.topologicalOrder == branch.topologicalOrder)
        #expect(view[14][Level.self] == 2)
        let totals = view.subtreeValues(
            initial: { _ in 0 },
            combining: { total, edge, child in
                total += view[edge][Length.self] + child
            }
        )
        #expect(totals[7] == 29)
        let order = view.subtreeValues(initial: { [$0] }, combining: { list, _, children in list += children })
        #expect(order[3] == [3, 7, 15, 14, 6, 13, 12])
        #expect(Array(view.children(of: 3)) == [7, 6])
        #expect(view.ancestorIndex().lowestCommonAncestor(of: 12, and: 14) == 3)
    }

    @Test func aViewCanPreserveSeveralRootsWithoutChoosingOne() {
        let tree = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 2)
        let forest = tree.filterVertices { $0 != 1 }
            .memoized()
            .orderingOutgoingEdges { $0.destination > $1.destination }
            .withVertexProperty(for: Level.self) { vertex, _ in vertex }
            .withEdgeProperty(for: Length.self) { _, _ in 1 }
        #expect(Array(forest.roots()) == [2, 3])
        #expect(Array(forest.children(of: 3)) == [7, 6])
        #expect(forest.ancestorIndex().distance(from: 4, to: 6) == nil)
        #expect(forest.reversed().treeCount == 2)
        #expect(forest.undirected().memoized().treeCount == 2)
    }

    @Test func reversingOrForgettingOrientationKeepsOneConnectedTree() throws {
        func size<T: Tree & VertexListGraph>(_ tree: T) -> Int { tree.vertexCount }
        func root<T: RootedTree>(_ tree: T) -> T.VertexDescriptor { tree.root }
        let tree = LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 2)
        let reversed = tree.reversed().memoized()
        #expect(size(reversed) == 7)
        #expect(reversed.inDegree(of: 1) == 2)
        let network = tree.undirected().withVertexProperty(for: Level.self) { vertex, _ in vertex }.memoized()
        #expect(size(network) == 7)
        let rerooted = try #require(network.rooted(at: 3))
        #expect(root(rerooted.memoized()) == 3)
    }

    @Test func validatingOtherStructureRetainsTreeQueries() throws {
        let tree = LazyTree(root: 0) { [$0 + 1] }.indexed(throughDepth: 3)
        let partitioned = try #require(BipartiteGraphView(tree))
        #expect(partitioned.heights()[partitioned.root] == 3)
        #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
            let ordered = try #require(tree.acyclicView())
            #expect(ordered.parent(of: 2) == 1)
            #expect(ordered.heights()[ordered.root] == 3)
        #endif
    }
}
