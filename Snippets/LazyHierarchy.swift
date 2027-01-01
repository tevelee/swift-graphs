import Graphs

let tree = LazyTree(root: 1) { n in [2 * n, 2 * n + 1] }
let visits = tree.search(from: tree.root, using: .bfs().stoppingAfterDiscovering(7))
let vertices = Array(visits.map(\.currentVertex))
print(vertices)  // [1, 2, 3, 4, 5, 6, 7]
print(Array(tree.children(of: 5)))  // [10, 11]

// snippet.hide
precondition(vertices == Array(1 ... 7))
precondition(Array(tree.children(of: 5)) == [10, 11])
