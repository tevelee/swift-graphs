// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    let minutes = WeightedGraph<String, UInt8> {
        ("East", "Bridge", 1)
        ("Bridge", "Park", 0)
        ("East", "Park", 0)
    }
    let free: Int? = minutes.shortestDistance(from: "East", to: "Park", using: .zeroOneBFS())
    precondition(free == 0)
    let costs = minutes.shortestPaths(from: "East", using: .dial(maximumEdgeWeight: 1))
    precondition(costs.distance(to: "Park") == .finite(0))
    // snippet.hide
    #if compiler(<6.2) || Connectivity
        let strategy = DAGPaths<WeightedGraph<String, UInt8>, UInt8>(weight: .value)
        precondition(minutes.shortestPath(from: "East", to: "Park", using: strategy)?.vertices == ["East", "Park"])
        precondition(minutes.longestPath(from: "East", to: "Park", using: strategy)?.vertices == ["East", "Bridge", "Park"])
    #endif
#endif
