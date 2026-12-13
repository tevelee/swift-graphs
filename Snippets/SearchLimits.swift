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
    let closed: (String, String) -> Bool = { _, to in to == "Bridge" }

    let nearby = roads.search(from: "Home", using: .bfs().disallowing(closed).withinHops(1))
    let shallow = roads.search(from: "Home", using: .dfs().disallowing(closed).withinDepth(2))

    precondition(nearby.map(\.currentVertex) == ["Home", "Park", "Depot"])
    precondition(Set(shallow.map(\.currentVertex)) == ["Home", "Park", "Market", "Depot"])

    let distance = roads.shortestDistance(from: "Home", to: "Market", using: .dijkstra(weight: .unit).disallowing(closed).withinCost(2))
    precondition(distance == 2)

    let affordable = roads.search(
        from: "Home",
        using: .dijkstra(weight: .unit)
            .disallowing(closed)
            .withinCost(2)
            .stoppingAfterExpanding(20)
    )
    precondition(affordable.settledPaths().distance(to: "Market") == 2)
    // snippet.hide

    let limited = roads.search(from: "Home", using: .bfs().stoppingAfterDiscovering(2))
    precondition(limited.map(\.currentVertex) == ["Home", "Park"])
    precondition(limited.map(\.currentVertex) == ["Home", "Park"])
    let ordered = roads.orderingOutgoingEdges { $0.destination < $1.destination }
    precondition(ordered.shortestPath(from: "Home", to: "Market")?.vertices == ["Home", "Bridge", "Market"])
    precondition(roads.shortestPath(from: "Home", to: "Market")?.vertices == ["Home", "Park", "Market"])
#endif
