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

    struct Road {
        let kind: String
        let minutes: Int
    }

    let roads = WeightedGraph<String, Road> {
        ("West", "East", Road(kind: "toll", minutes: 4))
        ("West", "Park", Road(kind: "local", minutes: 3))
        ("Park", "East", Road(kind: "local", minutes: 3))
    }

    let fewestTolls = roads.shortestPath(
        from: "West",
        to: "East",
        using: .zeroOneBFS(weight: .value { $0.kind == "toll" ? 1 : 0 })
    )
    let fastest = roads.shortestPath(
        from: "West",
        to: "East",
        using: .dial(maximumEdgeWeight: 4, weight: .value(\.minutes))
    )
    precondition(fewestTolls?.vertices == ["West", "Park", "East"])
    precondition(fastest?.vertices == ["West", "East"])
    // snippet.hide
    #if compiler(<6.2) || Connectivity
        let strategy = DAGPaths<WeightedGraph<String, UInt8>, UInt8>(weight: .value)
        precondition(minutes.shortestPath(from: "East", to: "Park", using: strategy)?.vertices == ["East", "Park"])
        precondition(minutes.longestPath(from: "East", to: "Park", using: strategy)?.vertices == ["East", "Bridge", "Park"])
    #endif
#endif
