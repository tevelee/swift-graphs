// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    var trains = KeyedGraph<String, Void, Int>()
    for station in ["Center", "Junction", "Airport"] {
        trains[station] = ()
    }
    trains.addEdge(from: "Center", to: "Airport", value: 45)
    trains.addEdge(from: "Center", to: "Junction", value: 10)
    trains.addEdge(from: "Junction", to: "Airport", value: 15)

    let direct = trains.shortestPath(from: "Center", to: "Airport")

    if let direct { print(direct.vertices) }
    let fastest = trains.shortestPath(from: "Center", to: "Airport", weight: .nonnegativeValue(\.self))
    if let fastest {
        print(fastest.vertices.joined(separator: " → "))
        let minutes = fastest.edges.reduce(0) { $0 + trains[$1] }
        print(minutes)
    }

    // snippet.hide
    precondition(direct?.vertices == ["Center", "Airport"])
    precondition(fastest?.vertices == ["Center", "Junction", "Airport"])
    precondition(fastest?.edges.reduce(0) { $0 + trains[$1] } == 25)
#endif
