// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    let roads = WeightedGraph<String, UInt> {
        ("Home", "Museum", 9)
        ("Home", "Park", 1)
        ("Park", "Museum", 2)
        ("Park", "Harbor", 5)
    }

    let prefix = roads.searchTree(from: "Home", using: .dijkstra(weight: .value).stoppingAfterExpanding(2))!
    print(Array(prefix.vertices()))  // ["Home", "Park"]

    let nearby = roads.searchTree(from: "Home", using: .dijkstra(weight: .value).withinCost(3))!
    print(Array(nearby.vertices()))  // ["Home", "Park", "Museum"]
    print(nearby.parent(of: "Museum")!)  // Park
    print(nearby.depth(of: "Museum")!)  // 2
    // snippet.hide
    precondition(Array(prefix.vertices()) == ["Home", "Park"])
    precondition(Array(nearby.vertices()) == ["Home", "Park", "Museum"])
    precondition(nearby.parent(of: "Museum") == "Park")
    precondition(nearby.depth(of: "Museum") == 2)
    precondition(nearby.edges().map { roads[$0] } == [1, 2])
#endif
