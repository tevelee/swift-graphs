// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    var trains = KeyedGraph<String, Void, UInt>()
    for station in ["Center", "Junction", "Airport"] {
        trains[station] = ()
    }
    trains.addEdge(from: "Center", to: "Airport", value: 45)
    trains.addEdge(from: "Center", to: "Junction", value: 10)
    trains.addEdge(from: "Junction", to: "Airport", value: 15)

    let direct = trains.shortestPath(from: "Center", to: "Airport")

    if let direct { print(direct.vertices) }
    let fastest = trains.shortestPathWithDistance(from: "Center", to: "Airport", weight: .value)
    if let fastest {
        print(fastest.path.vertices.joined(separator: " → "))
        print(fastest.distance)
    }

    // snippet.hide
    precondition(direct?.vertices == ["Center", "Airport"])
    precondition(fastest?.path.vertices == ["Center", "Junction", "Airport"])
    precondition(fastest?.distance == 25)
#endif
