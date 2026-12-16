// snippet.hide
#if compiler(<6.2) || Optimization
    // snippet.show
    import Graphs

    let roads = WeightedGraph<String, Int>(vertices: ["Island"]) {
        ("B", "A", 3)
        ("B", "C", 2)
        ("A", "C", 9)
    }.undirected()
    let selected = roads.minimumSpanningTree(weight: .value)
    let trees = selected.forest(in: roads)!
    print(trees.map(\.vertexCount))  // [1, 3]

    let mainland = trees.first { $0.contains("A") }!
    let trip = mainland.path(from: "C", to: "A")!
    print(trip.vertices)  // ["C", "B", "A"]
    print(trip.edges.map { roads[$0] })  // [2, 3]

    let hierarchy = mainland.rooted(at: "B")!
    print(hierarchy.depth(of: "A")!)  // 1
    // snippet.hide
    precondition(trees.map(\.vertexCount) == [1, 3])
    precondition(selected.tree(in: roads) == nil)
    precondition(trip.vertices == ["C", "B", "A"])
    precondition(trip.edges.map { roads[$0] } == [2, 3])
    precondition(hierarchy.depth(of: "A") == 1)
#endif
