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
                let expected = ids.filter { v in distances[root][v] == distances[root][u] + distances[u][v] }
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
