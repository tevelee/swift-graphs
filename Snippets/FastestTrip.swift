// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    var trains = KeyedGraph<String, NoValue, UInt>()
    for station in ["Center", "Junction", "Airport"] {
        trains.addVertex(station)
    }
    trains.addEdge(from: "Center", to: "Airport", value: 45)
    trains.addEdge(from: "Center", to: "Junction", value: 10)
    trains.addEdge(from: "Junction", to: "Airport", value: 15)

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
