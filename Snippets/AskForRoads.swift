// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    struct Road: EdgeProtocol, Sendable {
        var source: String
        var destination: String
        var minutes: UInt
    }

    let drives: [String: [(place: String, minutes: UInt)]] = [
        "Home": [("Station", 12), ("Office", 55)], "Station": [("Center", 18)], "Center": [("Office", 6)],
    ]

    let roads = AsyncIncidenceGraph(edges: { (place: String) in
        // Ask your server for the roads that leave this place.
        try await Task.sleep(nanoseconds: 1_000_000)
        return drives[place, default: []].map { Road(source: place, destination: $0.place, minutes: $0.minutes) }
    })

    let route = try await roads.shortestPath(from: "Home", to: "Office", weight: { $0.minutes })
    print(route?.vertices ?? [])  // ["Home", "Station", "Center", "Office"]
    // snippet.hide
    precondition(route?.vertices == ["Home", "Station", "Center", "Office"])
#endif
