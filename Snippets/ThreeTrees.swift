// snippet.hide
#if compiler(<6.2) || (Pathfinding && Optimization)
    // snippet.show
    import Graphs

    let roads = WeightedGraph<String, UInt> {
        ("S", "A", 4)
        ("S", "B", 3)
        ("S", "C", 9)
        ("B", "A", 2)
        ("A", "C", 1)
    }.undirected()

    let fewest = roads.searchTree(from: "S", using: .bfs())!
    let saved = roads.shortestPaths(from: "S", using: .dijkstra(weight: .value))
    let cheapest = saved.bound(to: roads).predecessorTree()!
    let selected = roads.minimumSpanningTree(weight: .value)
    let spanning = roads.retainingEdges(selected.edges).rooted(at: "S")!

    print(fewest.depth(of: "C")!)  // 1
    print(cheapest.depth(of: "C")!)  // 2
    print(spanning.depth(of: "C")!)  // 3

    let route = spanning.path(to: "C")!
    print(route.vertices)  // ["S", "B", "A", "C"]
    let totals = spanning.pathValues(initial: 0) { cost, edge in cost + roads[edge] }
    print(totals["C"]!)  // 6

    let branch = cheapest.subtree(rootedAt: "A")!
    print(Array(branch.vertices()))  // ["A", "C"]
    print(branch.edges().map { roads[$0] })  // [1]
    // snippet.hide
    precondition(route.vertices == ["S", "B", "A", "C"])
    precondition(totals == ["S": 0, "B": 3, "A": 5, "C": 6])
    precondition(fewest.depth(of: "C") == 1)
    precondition(cheapest.depth(of: "C") == 2)
    precondition(spanning.depth(of: "C") == 3)
    precondition(saved.distance(to: "C") == .finite(5))
    precondition(selected.totalWeight == 6)
    precondition(Array(branch.vertices()) == ["A", "C"])
    precondition(branch.edges().map { roads[$0] } == [1])
    let fromB = roads.shortestPaths(from: "B", using: .dijkstra(weight: .value))
    precondition(fromB.distance(to: "C") == .finite(3))
#endif
