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

    let fewest = trips.shortestPathWithDistance(from: "Center", to: "Airport")
    let fastest = trips.shortestPathWithDistance(from: "Center", to: "Airport", weight: .edge(\.minutes))
    let cheapest = trips.shortestPathWithDistance(from: "Center", to: "Airport", weight: .edge(\.fare))

    if let fastest {
        print(fastest.path.vertices.joined(separator: " → "))  // Center → Junction → Airport
        print(fastest.distance)  // 25
    }

    let weekend = trips.filterVertices { $0 != "Junction" }
    let minutes = weekend.shortestDistance(
        from: "Center",
        to: "Airport",
        using: .dijkstra(weight: .edge(\.minutes))
            .observing(.vertexExamined) { print($0) }
    )
    if let minutes { print(minutes) }  // 45
    // snippet.hide
    precondition(fewest?.path.vertices == ["Center", "Airport"])
    precondition(fastest?.path.vertices == ["Center", "Junction", "Airport"])
    precondition(cheapest?.path.vertices == ["Center", "Harbor", "Airport"])
    precondition(fewest?.path.edges.reduce(0) { $0 + $1.minutes } == 45)
    precondition(fewest?.path.edges.reduce(0) { $0 + $1.fare } == 8)
    precondition(fastest?.distance == 25)
    precondition(fastest?.path.edges.reduce(0) { $0 + $1.fare } == 12)
    precondition(cheapest?.path.edges.reduce(0) { $0 + $1.minutes } == 55)
    precondition(cheapest?.distance == 4)
    precondition(minutes == 45)
#endif
