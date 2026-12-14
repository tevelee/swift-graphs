// snippet.hide
#if compiler(<6.2) || (Pathfinding && Connectivity)
    // snippet.show
    import Graphs

    let roads = WeightedGraph<String, UInt> {
        ("West", "Park", 6)
        ("East", "Bridge", 1)
        ("Bridge", "Park", 2)
        ("East", "Park", 3)
        ("Park", "School", 1)
    }

    let visits = roads.search(fromAnyOf: ["West", "East"], using: .dijkstra(weight: .value))
    let nearest = visits.settledPaths()
    precondition(nearest.distance(to: "School") == 4)
    precondition(nearest.origin(of: "School") == "East")

    let routes = roads.allShortestPaths(
        from: "East",
        to: "School",
        using: .dijkstra(weight: .value).recordingAllPredecessors()
    )
    precondition(routes.count == 2)

    let saved = roads.shortestPaths(from: "East", using: .dijkstra(weight: .value).recordingAllPredecessors())
    precondition(saved.predecessors["Park"]?.count == 2)
    precondition(saved.distance(to: "School") == .finite(4))
    precondition(saved.path(to: "School", in: roads)?.source == "East")
    precondition(saved.allPaths(to: "School", in: roads).count == 2)

    let minutes = WeightedGraph<String, Int> {
        ("East", "Bridge", 1)
        ("Bridge", "Park", 0)
        ("East", "Park", 0)
    }
    let free = minutes.shortestDistance(from: "East", to: "Park", using: .zeroOneBFS(weight: .value))
    precondition(free == 0)
    let costs = minutes.shortestPaths(from: "East", using: .dial(maximumEdgeWeight: 1, weight: .value))
    precondition(costs.distance(to: "Park") == .finite(0))
    // snippet.hide
    let strategy = DAGPaths<WeightedGraph<String, Int>, Int>(weight: .value)
    precondition(minutes.shortestPath(from: "East", to: "Park", using: strategy)?.vertices == ["East", "Park"])
    precondition(minutes.longestPath(from: "East", to: "Park", using: strategy)?.vertices == ["East", "Bridge", "Park"])
#endif
