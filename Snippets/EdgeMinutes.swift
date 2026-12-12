// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    enum Minutes: EdgeProperty {
        static let defaultValue: UInt = 1
    }

    var streets = AdjacencyList()
    let home = streets.addVertex()
    let park = streets.addVertex()
    let school = streets.addVertex()
    streets.addEdge(from: home, to: school) { $0[Minutes.self] = 8 }
    streets.addEdge(from: home, to: park) { $0[Minutes.self] = 3 }
    streets.addEdge(from: park, to: school)

    let time = streets.shortestDistance(
        from: home,
        to: school,
        using: .dijkstra(weight: .property { $0[Minutes.self] })
    )
    if let time {
        print(time)  // 4
    }
    // snippet.hide
    precondition(time == 4)
#endif
