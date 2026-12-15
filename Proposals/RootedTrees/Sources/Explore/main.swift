import Graphs

let base = WeightedGraph<String, Int> {
    ("A", "B", 1)
    ("A", "C", 1)
    ("B", "D", 1)
    ("B", "E", 1)
    ("E", "F", 1)
    ("C", "G", 1)
    ("E", "G", 9)
}
let graph = base.undirected()
precondition(graph.rooted(at: "A") == nil)

// Select both orientations of each chosen edge, retaining every original vertex.
let mst = graph.minimumSpanningTree(weight: .value)
let chosen = Set(mst.edges.map(graph.edgeIdentity))
let spanning = graph.filterEdges { chosen.contains(graph.edgeIdentity(of: $0)) }
let tree = spanning.rooted(at: "A")!
let branch = tree.subtree(rootedAt: "B")!
precondition(Array(branch.children(of: branch.root)) == ["D", "E"])
let leaves = branch.vertices().filter { branch.isLeaf($0) }
precondition(leaves == ["D", "F"])
precondition(Array(branch.reversed().topologicalOrder) == Array(branch.vertices().reversed()))
print("Preorder", tree.vertices(), "subtree", branch.vertices())
precondition(branch.parent(of: "B") == nil && branch.depth(of: "F") == 2)
precondition(branch.lowestCommonAncestor(of: "D", and: "F") == "B")
precondition(tree.lowestCommonAncestor(of: "F", and: "G") == "A")

let sums = tree.distanceSums()
let heights = tree.heights()
print("Vertex, subtree size, height, sum of distances")
for v in tree.vertices() { print(v, tree.subtree(rootedAt: v)!.vertexCount, heights[v]!, sums[v]!) }
precondition(branch.vertexCount == 4 && heights["B"] == 2 && sums["B"] == 10)

// A directed route and separation in the underlying tree answer different questions.
let index = tree.ancestorIndex()
precondition(index.ancestor(of: "F", steps: 2) == "B" && index.distance(from: "F", to: "G") == 5)
precondition(tree.shortestPath(from: "F", to: "G") == nil)
precondition(tree.reversed().unweightedDistance(from: "F", to: "A") == 3)
checkTrees()
checkOrientation()
checkDeepTree()
checkForwardOnlyTree()
checkLazyIndex()
