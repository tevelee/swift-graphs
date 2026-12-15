import Graphs

let binary = LazyTree(root: 1) { n in [2 * n, 2 * n + 1] }
let tree = binary.indexed(throughDepth: 3)
let branch = tree.subtree(rootedAt: 3)!

print(Array(branch.vertices()))  // [3, 6, 12, 13, 7, 14, 15]
print(branch.depth(of: 14)!)  // 2
print(tree.depth(of: 14)!)  // 3
print(tree.isLeaf(14))  // true
print(binary.isLeaf(14))  // false

let index = tree.ancestorIndex()
print(index.ancestor(of: 14, steps: 2)!)  // 3
print(index.lowestCommonAncestor(of: 12, and: 14)!)  // 3
print(index.distance(from: 8, to: 15)!)  // 6

// snippet.hide
precondition(Array(branch.vertices()) == [3, 6, 12, 13, 7, 14, 15])
precondition(branch.parent(of: 3) == nil && tree.parent(of: 3) == 1)
precondition(branch.depth(of: 14) == 2 && tree.depth(of: 14) == 3)
precondition(tree.isLeaf(14) && !binary.isLeaf(14))
precondition(index.ancestor(of: 14, steps: 2) == 3)
precondition(index.lowestCommonAncestor(of: 12, and: 14) == 3)
precondition(index.distance(from: 8, to: 15) == 6)
