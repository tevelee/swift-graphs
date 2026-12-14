// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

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
    #if compiler(<6.2) || Connectivity
        let strategy = DAGPaths<WeightedGraph<String, Int>, Int>(weight: .value)
        precondition(minutes.shortestPath(from: "East", to: "Park", using: strategy)?.vertices == ["East", "Park"])
        precondition(minutes.longestPath(from: "East", to: "Park", using: strategy)?.vertices == ["East", "Bridge", "Park"])
    #endif
#endif
