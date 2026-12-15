import Graphs
import Testing

struct LazyTreeTests {
    private func outgoing<G: DirectedAcyclicGraph>(_ graph: G, from vertex: G.VertexDescriptor) -> [G.VertexDescriptor] {
        Array(graph.successors(of: vertex))
    }

    @Test func boundedSearchOnlyGeneratesTheRowsItNeeds() {
        var rows: [Int] = []
        let tree = LazyTree(root: 1) { n in
            rows.append(n)
            return [2 * n, 2 * n + 1]
        }
        let visits = tree.search(from: tree.root, using: .bfs().stoppingAfterDiscovering(7))
        #expect(rows.isEmpty)
        #expect(visits.map(\.currentVertex) == Array(1 ... 7))
        #expect(rows == [1, 2, 3])
        #expect(outgoing(tree, from: 5) == [10, 11])
        #expect(outgoing(tree.filterVertices { $0 < 5 }, from: 2) == [4])
        #expect(outgoing(tree.filterEdges { $0.destination.isMultiple(of: 2) }, from: 3) == [6])
    }

    @Test func cancellationPreservesNavigationWithoutAStoredOrder() throws {
        let lazy = LazyTree(root: 1) { n in [2 * n, 2 * n + 1] }
        try lazy.withTaskCancellation { tree in
            #expect(tree.root == 1)
            #expect(Array(tree.children(of: tree.root)) == [2, 3])
        }
    }

    @Test func aTreeNeedsNeitherHashingNorEnumeration() {
        struct Node { let depth: Int }
        let tree = LazyTree(root: Node(depth: 0)) { node in
            node.depth == 0 ? [Node(depth: 1)] : []
        }
        let children = tree.children(of: tree.root)
        #expect(children.map(\.depth) == [1])
        #expect(!tree.isLeaf(tree.root))
        #expect(children.allSatisfy(tree.isLeaf))
    }
}
