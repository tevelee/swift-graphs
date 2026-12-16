import Graphs
import Testing

struct TreeQueryTests {
    @Test func allFiveVertexGraphsAgainstAnIndependentDistanceMatrix() throws {
        let ids = Array(0 ..< 5)
        let pairs = ids.flatMap { u in ids.filter { $0 > u }.map { v in (u, v) } }
        var accepted = 0
        for mask in 0 ..< 1024 {
            var base = WeightedGraph<Int, Int>(vertices: ids) {}
            var distances = ids.map { u in ids.map { v in u == v ? 0 : 100 } }
            for (i, (u, v)) in pairs.enumerated() where mask & (1 << i) != 0 {
                base.addEdge(from: u, to: v, value: 1)
                distances[u][v] = 1
                distances[v][u] = 1
            }
            for k in ids {
                for i in ids {
                    for j in ids {
                        let d = min(distances[i][j], distances[i][k] + distances[k][j])
                        distances[i][j] = d
                    }
                }
            }
            let valid = mask.nonzeroBitCount == 4 && !distances[0].contains(100)
            for root in ids {
                let result = base.undirected().rooted(at: root)
                try #require(valid == (result != nil), "mask \(mask), root \(root)")
                guard let tree = result else { continue }
                accepted += 1
                let sums = tree.distanceSums()
                let index = tree.ancestorIndex()
                let sizes = tree.subtreeValues(initial: { _ in 1 }, combining: { total, _, size in total += size })
                let heights = tree.heights()
                for u in ids {
                    let sub = try #require(tree.subtree(rootedAt: u))
                    #expect(index.parent(of: u) == tree.parent(of: u))
                    let expected = ids.filter { v in distances[root][v] == distances[root][u] + distances[u][v] }
                    let children = expected.filter { distances[u][$0] == 1 }
                    #expect(tree.children(of: u).sorted() == children)
                    #expect(tree.isLeaf(u) == children.isEmpty)
                    #expect(Set(sub.vertices()) == Set(expected) && sub.parent(of: u) == nil)
                    #expect(sizes[u] == expected.count)
                    #expect(sub.edgeCount == expected.count - 1)
                    #expect(sub.edges().allSatisfy { sub.source(of: $0) != nil && sub.destination(of: $0) != nil })
                    #expect(sums[u] == distances[u].reduce(0, +))
                    #expect(heights[u] == expected.map { distances[u][$0] }.max())
                    for v in ids {
                        let lca = try #require(tree.lowestCommonAncestor(of: u, and: v))
                        #expect(index.lowestCommonAncestor(of: u, and: v) == lca)
                        #expect(index.distance(from: u, to: v) == distances[u][v])
                        #expect(index.ancestor(of: u, steps: distances[u][lca]) == lca)
                        #expect(distances[root][lca] * 2 == distances[root][u] + distances[root][v] - distances[u][v])
                        #expect(distances[root][lca] + distances[lca][u] == distances[root][u])
                        #expect(distances[root][lca] + distances[lca][v] == distances[root][v])
                        #expect(sub.depth(of: v) == (expected.contains(v) ? distances[u][v] : nil))
                    }
                }
            }
        }
        #expect(accepted == 625)
    }

    @Test func binaryLiftingOnALongChainAndSubtree() throws {
        let n = 4097
        let chain = InlineGraph(vertices: 0 ..< n) { v in v + 1 < n ? [v + 1] : [] }
        let tree = try #require(chain.rooted(at: 0))
        let index = tree.ancestorIndex()
        for i in 0 ..< n {
            #expect(index.ancestor(of: n - 1, steps: i) == n - 1 - i)
            #expect(index.lowestCommonAncestor(of: n - 1, and: i) == i)
        }
        #expect(index.ancestor(of: n - 1, steps: n) == nil)
        let tail = try #require(tree.subtree(rootedAt: 100)).ancestorIndex()
        #expect(tail.ancestor(of: 101, steps: 2) == nil && tail.ancestor(of: 101, steps: 1) == 100)
    }

    // Breadth-first numbering supplies an order without exposing incoming edges.
    private struct BinaryTree: RootedTree, TopologicallyOrderedGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Int
        let root = 1
        let vertexCount = 7
        var topologicalOrder: ClosedRange<Int> { 1 ... vertexCount }
        func vertices() -> ClosedRange<Int> { topologicalOrder }
        func outgoingEdges(of v: Int) -> [Int] { v <= vertexCount / 2 ? [2 * v, 2 * v + 1] : [] }
        func outDegree(of v: Int) -> Int { outgoingEdges(of: v).count }
        func source(of edge: Int) -> Int? { edge / 2 }
        func destination(of edge: Int) -> Int? { edge }
    }

    @Test func orderedTreeNeedsNoIncomingEdges() {
        let tree = BinaryTree()
        let index = tree.ancestorIndex()
        let routes = tree.pathValues(initial: [tree.root]) { $0 + [$1] }
        #expect(routes[6] == [1, 3, 6])
        #expect(tree.heights() == [1: 2, 2: 1, 3: 1, 4: 0, 5: 0, 6: 0, 7: 0])
        let hops = tree.undirectedEccentricities()
        #expect(hops.radius == .finite(2) && hops.diameter == .finite(4))
        #expect(hops.values[5] == .finite(4))
        #expect(index.parent(of: tree.root) == nil && index.parent(of: 7) == 3)
        #expect(index.ancestor(of: 7, steps: 2) == tree.root)
        #expect(index.lowestCommonAncestor(of: 4, and: 5) == 2)
        #expect(index.lowestCommonAncestor(of: 5, and: 6) == tree.root)
        #expect(index.distance(from: 4, to: 7) == 4)
        #expect(index.distance(from: 0, to: 7) == nil && index.ancestor(of: 4, steps: -1) == nil)
    }

    @Test func subtreeValuesPreserveOrderAndPayloads() throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 3, 5)
            (0, 1, 2)
            (1, 2, 1)
        }
        let tree = try #require(graph.rooted(at: 0))
        let weights = tree.subtreeValues(
            initial: { _ in 0 },
            combining: { value, edge, child in
                value += tree[edge] + child
            }
        )
        #expect(weights == [0: 8, 3: 0, 1: 1, 2: 0])
        let paths = tree.subtreeValues(initial: { [$0] }, combining: { order, _, child in order += child })
        #expect(paths[0] == [0, 3, 1, 2])
        let branch = try #require(tree.subtree(rootedAt: 1))
        #expect(branch.distanceSums(as: UInt.self) == [1: 1, 2: 1])
        #expect(branch.lowestCommonAncestor(of: 0, and: 2) == nil)
        #expect(branch.ancestorIndex().lowestCommonAncestor(of: 1, and: 0) == nil)
        let tip = try #require(branch.subtree(rootedAt: 2))
        #expect(tip.distanceSums() == [2: 0])
        #expect(tip.ancestorIndex().distance(from: 2, to: 2) == 0)
    }

    @Test func optionalContributionsAndThrownErrors() throws {
        enum Stop: Error { case leaf }
        let tree = LazyTree(root: 0) { i in i == 0 ? [1] : [] }.indexed()
        let labels: [Int: Int?] = tree.subtreeValues(
            initial: { _ in nil },
            combining: { label, _, child in
                if child == nil { label = 1 }
            }
        )
        #expect(labels.count == 2 && labels[0] == 1)
        #expect(throws: Stop.self) {
            try tree.subtreeValues(initial: { _ in 0 }, combining: { _, _, _ in throw Stop.leaf })
        }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension TreeQueryTests {
        @Test func selectAnUndirectedSpanningTreeBeforeRooting() throws {
            let links = WeightedGraph<String, Int> {
                ("A", "B", 1)
                ("A", "C", 1)
                ("B", "D", 1)
                ("B", "E", 1)
                ("E", "F", 1)
                ("C", "G", 1)
                ("E", "G", 9)
            }
            let graph = links.undirected()
            #expect(graph.rooted(at: "A") == nil)
            let spanning = try #require(graph.minimumSpanningTree(weight: .value))
            let hierarchy = try #require(spanning.rooted(at: "A"))
            #expect(hierarchy.distanceSums()["B"] == 10)
            #expect(hierarchy.ancestorIndex().distance(from: "F", to: "G") == 5)
            #expect(hierarchy.lowestCommonAncestor(of: "F", and: "G") == "A")
            #expect(hierarchy.heights()["B"] == 2)
            let rerooted = try #require(spanning.rooted(at: "F"))
            #expect(rerooted.distanceSums() == hierarchy.distanceSums())
        }
    }
#endif
