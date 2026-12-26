// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    let trains = WeightedGraph<String, UInt> {
        ("Center", "Airport", 45)
        ("Center", "Junction", 10)
        ("Junction", "Airport", 15)
    }

    let direct = trains.shortestPath(from: "Center", to: "Airport")

    if let direct { print(direct.vertices) }
    let airport = trains.search(from: "Center", using: .dijkstra(weight: .value { $0 }))
        .first { $0.currentVertex == "Airport" }
    if let airport {
        print(airport.vertices(in: trains).joined(separator: " → "))
        print(airport.currentDistance())
    }

    // snippet.hide
    precondition(direct?.vertices == ["Center", "Airport"])
    precondition(airport?.vertices(in: trains) == ["Center", "Junction", "Airport"])
    precondition(airport?.currentDistance() == 25)
#endif
