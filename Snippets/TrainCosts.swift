// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    struct Train: EdgeProtocol {
        let source, destination: String
        let minutes, fare: UInt
    }

    let trips = InlineGraph(edges: [
        Train(source: "Center", destination: "Airport", minutes: 45, fare: 8),
        Train(source: "Center", destination: "Junction", minutes: 10, fare: 5),
        Train(source: "Junction", destination: "Airport", minutes: 15, fare: 7),
        Train(source: "Center", destination: "Harbor", minutes: 30, fare: 2),
        Train(source: "Harbor", destination: "Airport", minutes: 25, fare: 2),
    ])

    let fewest = trips.shortestPath(from: "Center", to: "Airport")
    let fastest = trips.shortestPath(from: "Center", to: "Airport", weight: .edge(\.minutes))
    let cheapest = trips.shortestPath(from: "Center", to: "Airport", weight: .edge(\.fare))

    if let fastest {
        print(fastest.vertices.joined(separator: " → "))  // Center → Junction → Airport
        print(fastest.total(using: trips.edgeMap(\.minutes)))  // 25
    }

    let weekend = trips.filterVertices { $0 != "Junction" }
    let weekendMinutes = weekend.shortestDistance(
        from: "Center",
        to: "Airport",
        using: .dijkstra(weight: .edge(\.minutes))
            .observing(.vertexExamined) { print($0) }
    )
    if let weekendMinutes { print(weekendMinutes) }  // 45
    // snippet.hide
    let stations = ["Junction", "Harbor"]
    let byTime = trips.searchStrategy(.dijkstra(weight: .edge(\.minutes)))
    let nearest = trips.search(fromAnyOf: stations, using: byTime).settledPaths()
    precondition(nearest.origin(of: "Airport") == "Junction")
    precondition(nearest.distance(to: "Airport") == 15)
    precondition(trips.shortestPath(fromAnyOf: stations, to: "Airport", using: byTime)?.source == "Junction")
    precondition(fewest?.vertices == ["Center", "Airport"])
    precondition(fastest?.vertices == ["Center", "Junction", "Airport"])
    precondition(cheapest?.vertices == ["Center", "Harbor", "Airport"])
    let travelTime = trips.edgeMap(\.minutes)
    let fares = trips.edgeMap(\.fare)
    precondition(fewest?.total(using: travelTime) == 45)
    precondition(fewest?.total(using: fares) == 8)
    precondition(fastest?.total(using: travelTime) == 25)
    precondition(fastest?.total(using: fares) == 12)
    precondition(cheapest?.total(using: travelTime) == 55)
    precondition(cheapest?.total(using: fares) == 4)
    precondition(weekendMinutes == 45)
#endif
