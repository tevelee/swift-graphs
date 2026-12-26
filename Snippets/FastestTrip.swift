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
    if let airport, let route = airport.shortestPath(to: "Airport", in: trains) {
        print(route.vertices.joined(separator: " → "))
        print(airport.currentDistance())
    }

    // snippet.hide
    precondition(direct?.vertices == ["Center", "Airport"])
    precondition(airport?.shortestPath(to: "Airport", in: trains)?.vertices == ["Center", "Junction", "Airport"])
    precondition(airport?.currentDistance() == 25)
#endif
