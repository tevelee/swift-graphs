import Graphs

var expanded = [Int]()
let numbers = LazyIncidenceGraph { (n: Int) in
    expanded.append(n)
    return [2 * n, 2 * n + 1]
}
let tree = numbers.searchTree(from: 1, using: .bfs().stoppingAfterExpanding(2))!
print(expanded)  // [1, 2]
print(Array(tree.vertices()))  // [1, 2, 4, 5, 3]
print(tree.subtree(rootedAt: 2)!.vertexCount)  // 3
// snippet.hide
precondition(expanded == [1, 2])
precondition(Array(tree.vertices()) == [1, 2, 4, 5, 3])
precondition(tree.subtree(rootedAt: 2)?.vertexCount == 3)
precondition(tree.isLeaf(3))
