// snippet.hide
#if compiler(<6.2) || Optimization
    // snippet.show
    import Graphs

    let roads = WeightedGraph<String, Int>(vertices: ["Island"]) {
        ("B", "A", 3)
        ("B", "C", 2)
        ("A", "C", 9)
    }.undirected()
    let forest = roads.minimumSpanningForest(weight: .value)
    if let weight = forest.totalWeight { print(forest.treeCount, weight) }  // 2 5
    let trip = forest.path(from: "C", to: "A")!
    print(trip.vertices)  // ["C", "B", "A"]
    print(trip.edges.map { roads[$0] })  // [2, 3]

    let mainland = roads.minimumSpanningTree(using: .prim(weight: .value).startingAt("B"))!
    let hierarchy = mainland.rooted(at: "B")!
    print(hierarchy.depth(of: "A")!)  // 1
    // snippet.hide
    precondition(forest.treeCount == 2 && forest.totalWeight == 5)
    precondition(roads.minimumSpanningTree(weight: .value) == nil)
    precondition(trip.vertices == ["C", "B", "A"])
    precondition(trip.edges.map { roads[$0] } == [2, 3])
    precondition(hierarchy.depth(of: "A") == 1)
#endif
