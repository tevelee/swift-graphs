import Graphs

func checkTrees() {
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
            precondition(valid == (result != nil))
            guard let tree = result else { continue }
            accepted += 1
            let sums = tree.distanceSums()
            let index = tree.ancestorIndex()
            let heights = tree.heights()
            for u in ids {
                let sub = tree.subtree(rootedAt: u)!
                precondition(index.parent(of: u) == tree.parent(of: u))
                let expected = ids.filter { v in distances[root][v] == distances[root][u] + distances[u][v] }
                let children = expected.filter { distances[u][$0] == 1 }
                precondition(tree.children(of: u).sorted() == children)
                precondition(tree.isLeaf(u) == children.isEmpty)
                precondition(Set(sub.vertices()) == Set(expected) && sub.parent(of: u) == nil)
                precondition(sums[u] == distances[u].reduce(0, +))
                precondition(heights[u] == expected.map { distances[u][$0] }.max())
                for v in ids {
                    let lca = tree.lowestCommonAncestor(of: u, and: v)!
                    precondition(index.lowestCommonAncestor(of: u, and: v) == lca)
                    precondition(index.distance(from: u, to: v) == distances[u][v])
                    precondition(index.ancestor(of: u, steps: distances[u][lca]) == lca)
                    precondition(distances[root][lca] * 2 == distances[root][u] + distances[root][v] - distances[u][v])
                    precondition(distances[root][lca] + distances[lca][u] == distances[root][u])
                    precondition(distances[root][lca] + distances[lca][v] == distances[root][v])
                    precondition(sub.depth(of: v) == (expected.contains(v) ? distances[u][v] : nil))
                }
            }
        }
    }
    precondition(accepted == 625)
    print("Validated 1,024 undirected graphs at each of five roots, including", accepted, "rooted trees")
}

func checkDeepTree() {
    let n = 4097
    let chain = InlineGraph(vertices: 0 ..< n) { v in v + 1 < n ? [v + 1] : [] }
    let tree = chain.rooted(at: 0)!
    let index = tree.ancestorIndex()
    for i in 0 ..< n {
        precondition(index.ancestor(of: n - 1, steps: i) == n - 1 - i)
        precondition(index.lowestCommonAncestor(of: n - 1, and: i) == i)
    }
    precondition(index.ancestor(of: n - 1, steps: n) == nil)
    let tail = tree.subtree(rootedAt: 100)!.ancestorIndex()
    precondition(tail.ancestor(of: 101, steps: 2) == nil && tail.ancestor(of: 101, steps: 1) == 100)
    print("Verified jumps on a 4,097-vertex chain and a rooted subtree")
}

func checkOrientation() {
    let empty = WeightedGraph<Int, Int>()
    precondition(empty.rooted(at: 0) == nil)
    let chain = InlineGraph(edges: [(0, 1), (1, 2)])
    let tree = chain.rooted(at: 0)!
    precondition(chain.rooted(at: 1) == nil && chain.rooted(at: 42) == nil)
    precondition(tree.lowestCommonAncestor(of: 1, and: 1) == 1 && !tree.isAncestor(1, of: 1))
    let branch = tree.subtree(rootedAt: 1)!
    precondition(branch.parent(of: 1) == nil && branch.depth(of: 2) == 1 && branch.depth(of: 0) == nil)
    precondition(branch.inDegree(of: 1) == 0 && branch.subtree(rootedAt: 0) == nil)
    precondition(branch.destination(of: chain.outgoingEdges(of: 0).first!) == nil)
    precondition(InlineGraph(edges: [(0, 1), (2, 1)]).rooted(at: 0) == nil)
    let parallel = WeightedGraph<Int, Int>(vertices: [2]) {
        (0, 1, 1)
        (0, 1, 2)
    }
    precondition(parallel.undirected().rooted(at: 0) == nil)
    let loop = WeightedGraph<Int, Int>(vertices: [1]) { (0, 0, 1) }
    precondition(loop.undirected().rooted(at: 0) == nil)
    let single = WeightedGraph<Int, Int>(vertices: [1]) {}
    precondition(single.undirected().rooted(at: 1)?.distanceSums()[1] == 0)
    print("Verified directed roots, subtree boundaries, loops, parallel edges and isolates")
}

// Breadth-first numbering supplies an order without exposing incoming edges.
private struct BinaryTree: Tree, TopologicallyOrderedGraph {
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

func checkForwardOnlyTree() {
    let tree = BinaryTree()
    let index = tree.ancestorIndex()
    precondition(tree.heights() == [1: 2, 2: 1, 3: 1, 4: 0, 5: 0, 6: 0, 7: 0])
    precondition(index.parent(of: tree.root) == nil && index.parent(of: 7) == 3)
    precondition(index.ancestor(of: 7, steps: 2) == tree.root)
    precondition(index.lowestCommonAncestor(of: 4, and: 5) == 2)
    precondition(index.lowestCommonAncestor(of: 5, and: 6) == tree.root)
    precondition(index.distance(from: 4, to: 7) == 4)
    precondition(index.distance(from: 0, to: 7) == nil && index.ancestor(of: 4, steps: -1) == nil)
    print("Verified heights and indexed parent queries on a forward-only tree")
}

func checkLazyIndex() {
    var rows = [Int]()
    let lazy = LazyTree(root: 1) { n in
        rows.append(n)
        return [2 * n, 2 * n + 1]
    }
    let tree = lazy.indexed(throughDepth: 3)
    let reads = rows
    precondition(tree.vertexCount == 15 && tree.heights()[1] == 3)
    precondition(tree.topologicalOrder.first == 1 && tree.parent(of: 14) == 7)
    precondition(tree.isLeaf(8) && tree.ancestorIndex().distance(from: 8, to: 15) == 6)
    precondition(tree.subtree(rootedAt: 3)!.vertexCount == 7 && rows == reads)
    precondition(rows.allSatisfy { $0 <= 15 })
    precondition(!lazy.isLeaf(8))
    let root = lazy.indexed(throughDepth: 0)
    precondition(root.vertexCount == 1 && root.isLeaf(root.root))
    let chain = LazyTree(root: 0) { i in i < 4 ? [i + 1] : [] }
    precondition(Array(chain.indexed().vertices()) == Array(0 ... 4))
    print("Verified bounded and complete indexing of lazy trees")
}
