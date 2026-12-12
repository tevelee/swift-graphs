// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    struct Train: EdgeProtocol {
        let source, destination: String
        let minutes: UInt
    }

    let trips = InlineGraph(edges: [
        Train(source: "Center", destination: "Airport", minutes: 45),
        Train(source: "Center", destination: "Junction", minutes: 10),
        Train(source: "Junction", destination: "Airport", minutes: 15),
    ])

    let fewest = trips.shortestPath(from: "Center", to: "Airport")
    let fastest = trips.shortestPath(from: "Center", to: "Airport", weight: .edge(\.minutes))
    if let fewest, let fastest {
        print(fewest.vertices)  // ["Center", "Airport"]
        print(fastest.vertices)  // ["Center", "Junction", "Airport"]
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
    precondition(fewest?.vertices == ["Center", "Airport"])
    precondition(fastest?.vertices == ["Center", "Junction", "Airport"])
    precondition(fastest?.edges.reduce(0) { $0 + $1.minutes } == 25)
    precondition(minutes == 45)
#endif
