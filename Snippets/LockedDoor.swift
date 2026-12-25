// snippet.hide
#if compiler(<6.2) || DerivedGraphs
    // snippet.show
    import Graphs

    let rooms = InlineGraph(edges: [
        ("Hall", "Exit"),
        ("Hall", "Key"),
        ("Key", "Hall"),
    ])

    // The exit is locked. Entering the key room unlocks it for the rest of the trip.
    let maze = rooms.expanded(initialState: false) { hasKey, edge in
        if edge.destination == "Exit" && !hasKey { return nil }
        return hasKey || edge.destination == "Key"
    }

    let route = maze.shortestPath(
        from: maze.start(at: "Hall"),
        until: { $0.vertex == "Exit" },
        using: .bfs()
    )

    if let route {
        print(route.vertices.map(\.vertex))  // ["Hall", "Key", "Hall", "Exit"]
        print(route.vertices.map(\.state))  // [false, true, true, true]
    }
    // snippet.hide
    precondition(route?.vertices.map(\.vertex) == ["Hall", "Key", "Hall", "Exit"])
    precondition(route?.vertices.map(\.state) == [false, true, true, true])
    precondition(route?.edges.map(\.edge.destination) == ["Key", "Hall", "Exit"])
#endif
