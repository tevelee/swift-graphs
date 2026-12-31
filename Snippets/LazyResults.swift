// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    let roads = WeightedGraph<String, UInt> {
        ("Home", "Bridge", 2)
        ("Bridge", "Park", 2)
        ("Home", "Market", 1)
        ("Market", "Park", 3)
        ("Home", "Park", 6)
    }

    // The fastest route that avoids Bridge
    let ranked = roads.allPaths(from: "Home", to: "Park", using: .yen(weight: .value))
    let open = ranked.first { !$0.vertices.contains("Bridge") }
    precondition(open?.vertices == ["Home", "Market", "Park"])

    // Only consider ties for the best time. Stop at the first one that avoids Bridge.
    let alternatives = roads.lazy.allShortestPaths(from: "Home", to: "Park", weight: .value)
        .filter { !$0.vertices.contains("Bridge") }
        .map(\.vertices)
        .prefix(1)
    precondition(Array(alternatives) == [["Home", "Market", "Park"]])

    // Keep the search result to explore tied routes to several destinations.
    let saved = roads.shortestPaths(from: "Home", using: .dijkstra(weight: .value).recordingAllPredecessors())
    let options = saved.paths(to: "Park", in: roads)
    let iterator = options.makeIterator()
    let first = iterator.next()
    let second = iterator.next()
    precondition(first?.vertices != second?.vertices)
    // snippet.hide
    precondition(first != nil && second != nil && iterator.next() == nil)
    precondition(Array(roads.lazy.shortestDistancesForAllPairs(repeating: .bfs()).prefix(2)).count == 2)
    precondition(Array(roads.lazy.shortestPathsForAllPairs(repeating: .dijkstra(weight: .value)).prefix(1)).count == 1)
#endif
