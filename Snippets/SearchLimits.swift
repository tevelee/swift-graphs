// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    let roads = InlineGraph {
        Vertex("Home", to: "Park", "Bridge", "Depot")
        Vertex("Park", to: "Market")
        Vertex("Bridge", to: "Market")
        Vertex("Market", to: "School")
    }

    // With all roads open, one expansion discovers three neighbors.
    var discovered: [String] = []
    let first = roads.search(
        from: "Home",
        using: .bfs().stoppingAfterExpanding(1).observing(.vertexDiscovered) { discovered.append($0) }
    )
    precondition(first.map(\.currentVertex) == ["Home"])
    precondition(discovered == ["Home", "Park", "Bridge", "Depot"])

    let closed: (String, String) -> Bool = { _, to in to == "Bridge" }

    // Breadth-first search limits hops. Depth-first search limits the depth of a branch.
    let local = roads.searchStrategy(.bfs().disallowing(closed).withinHops(1))
    let nearby = roads.search(from: "Home", using: local)
    let shallow = roads.search(from: "Home", using: .dfs().disallowing(closed).withinDepth(2))

    precondition(nearby.map(\.currentVertex) == ["Home", "Park", "Depot"])
    precondition(Set(shallow.map(\.currentVertex)) == ["Home", "Park", "Market", "Depot"])

    let budget = roads.searchStrategy(.dijkstra(weight: .unit))
        .disallowing(closed)
        .withinCost(2)
        .stoppingAfterExpanding(20)
    let distance = roads.shortestDistance(from: "Home", to: "Market", using: budget)
    precondition(distance == 2)

    let affordable = roads.search(from: "Home", using: budget).settledPaths()
    precondition(affordable.distance(to: "Market") == 2)
    // snippet.hide

    precondition(roads.traverse(from: "Home", using: local).vertices == ["Home", "Park", "Depot"])
    precondition(roads.shortestPaths(from: "Home", using: local).distance(to: "Market") == .infinite)
    precondition(roads.shortestPathsForAllPairs(repeating: local).distance(from: "Park", to: "Market") == .finite(1))
    precondition(roads.traverse(from: "Home", using: budget.traversal(edges: .relaxed)).edges.count == 3)
    let limited = roads.search(from: "Home", using: .bfs().stoppingAfterDiscovering(2))
    precondition(limited.map(\.currentVertex) == ["Home", "Park"])
    precondition(limited.map(\.currentVertex) == ["Home", "Park"])
    let ordered = roads.orderingOutgoingEdges { $0.destination < $1.destination }
    precondition(ordered.shortestPath(from: "Home", to: "Market")?.vertices == ["Home", "Bridge", "Market"])
    precondition(roads.shortestPath(from: "Home", to: "Market")?.vertices == ["Home", "Park", "Market"])
#endif
