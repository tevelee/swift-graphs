// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    let roads = WeightedGraph<String, UInt> {
        ("West", "Park", 6)
        ("East", "Bridge", 1)
        ("Bridge", "Park", 2)
        ("East", "Park", 3)
        ("Park", "School", 1)
    }

    let stations = ["West", "East"]
    let fastest = roads.searchStrategy(.dijkstra())

    // Fewest hops from either station
    let hops = roads.unweightedDistance(fromAnyOf: stations, to: "School")
    precondition(hops == 2)

    // Travel time from the closest station
    let time = roads.shortestDistance(fromAnyOf: stations, to: "School", weight: .value)
    precondition(time == 4)

    // Which station to use
    let trip = roads.shortestPath(fromAnyOf: stations, to: "School", using: fastest)
    precondition(trip?.source == "East")

    // Reach any open stop from either station
    let openStops: Set<String> = ["Park", "Bridge"]
    let first = roads.shortestPath(fromAnyOf: stations, until: openStops.contains, weight: .value)
    precondition(first?.vertices == ["East", "Bridge"])
    let minutesToOpenStop = roads.shortestDistance(fromAnyOf: stations, until: openStops.contains, using: fastest)
    precondition(minutesToOpenStop == 1)

    // Several destinations, sharing one search
    let nearest = roads.search(fromAnyOf: stations, using: fastest).settledPaths()
    precondition(nearest.origin(of: "Park") == "East")
    precondition(nearest.distance(to: "School") == 4)
    precondition(nearest.origin(of: "School") == "East")

    // With only two expansions, the search settles both stations but no destinations.
    var minutes: [String: UInt] = [:]
    let complete = roads.shortestDistances(
        fromAnyOf: stations,
        storingIn: &minutes.propertyMap,
        using: fastest.stoppingAfterExpanding(2)
    )
    precondition(!complete && minutes == ["West": 0, "East": 0])

    // Every station's territory
    let forest = roads.searchForest(fromAnyOf: stations, using: fastest)!
    precondition(forest.tree(containing: "School")?.root == "East")
    precondition(forest.trees.map(\.vertexCount).sorted() == [1, 4])

    // Two four-minute routes, only one of them with two hops
    let saved = roads.shortestPaths(from: "East", using: fastest.recordingAllPredecessors())
    precondition(saved.isComplete)
    precondition(saved.predecessors["Park"]?.count == 2)
    precondition(saved.distance(to: "School") == .finite(4))
    precondition(saved.pathCount(to: "School", in: roads) == 2)
    precondition(roads.shortestPathCount(from: "East", to: "School") == 1)

    // Pick a destination once, then inspect every fastest route to it.
    let trips = saved.bound(to: roads)
    let stops: Set = ["School", "Park"]
    let stop = trips.closestVertex(where: stops.contains)!
    precondition(stop == "Park")
    precondition(trips.pathCount(to: stop) == 2)
    precondition(trips.predecessorSubgraph(to: stop)?.edgeCount == 3)
    // snippet.hide
    precondition(trips.shortestDistance(where: stops.contains) == 3)
    precondition(trips.shortestPath(where: stops.contains)?.destination == stop)
    precondition(saved.allPaths(to: "School", in: roads).count == 2)
    precondition(saved.path(to: "School", in: roads)?.source == "East")
    precondition(roads.shortestDistance(fromAnyOf: stations, to: "School", using: fastest) == 4)
    let routes = roads.allShortestPaths(from: "East", to: "School", using: fastest.recordingAllPredecessors())
    precondition(routes.count == 2)
    let interrupted = roads.shortestPaths(from: "East", using: fastest.stoppingAfterExpanding(1).recordingAllPredecessors())
    precondition(!interrupted.isComplete)
#endif
