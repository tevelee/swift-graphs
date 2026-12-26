import Graphs

// A breadth-first visit had a type of its own for a depth in 0.12.0 and returns an optional later. ReleasedNames.swift reads the first.
func hops(_ depth: Int?) -> Int? { depth }

/// Bounds searches by hops and reads the depth of each vertex. Literals and conversions to `Int` compile with both releases.
func hopCounts() {
    let line = InlineGraph(edges: [(0, 1), (1, 2), (2, 3)])
    let near = Array(line.search(from: 0, using: .bfs().withinHops(2)))
    precondition(near.map { Int($0.depth()) } == [0, 1, 2])
    precondition(hops(near[0].depth(of: 1)) == 1 && hops(near[0].depth(of: 3)) == nil)
    precondition(hops(near[2].propertyMap[2][near[2].distanceProperty]) == 2)

    let deep = Array(line.search(from: 0, using: .dfs().withinDepth(1)))
    precondition(deep.map { Int($0.depth()) } == [1, 0])
    precondition(deep[1].depth(of: 1).map { Int($0) } == 1 && deep[1].depth(of: 2) == nil)
    precondition(deep[1].propertyMap[1][deep[1].depthProperty] == deep[0].depth())
    precondition(line.search(from: 0, using: .dfs(order: .preorder).withinDepth(1)).elementsEqual([0, 1]))
    precondition(line.traverse(from: 0, using: .dfs().withinDepth(2, revisiting: .whenShallower)).vertices.count == 3)
    precondition(Array(line.search(from: 0, using: .iterativelyDeepeningDFS(maxDepth: 1))).count == 2)
    precondition(LazyTree(root: 1) { [$0 * 2, $0 * 2 + 1] }.indexed(throughDepth: 1).vertexCount == 3)
    print("Verified \(#function)")
}
