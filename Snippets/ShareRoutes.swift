// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    enum Name: VertexProperty {
        static let defaultValue = "Unnamed stop"
    }

    enum Minutes: EdgeProperty {
        static let defaultValue: UInt = 1
    }

    var streets = AdjacencyList()
    let home = streets.addVertex { $0[Name.self] = "Home" }
    let park = streets.addVertex { $0[Name.self] = "Park" }
    let school = streets.addVertex { $0[Name.self] = "School" }
    streets.addEdge(from: home, to: park)
    streets.addEdge(from: park, to: school)
    streets.addEdge(from: home, to: school) { $0[Minutes.self] = 8 }

    let roads = KeyedGraph(
        streets,
        vertexValue: { streets[$0][Name.self] },
        weight: .property(Minutes.self)
    )

    let planner = Task.detached {
        let route = roads.shortestPath(from: home, to: school, weight: .value)
        return route?.vertices.map(roads.storedValue(of:))
    }

    streets[park][Name.self] = "Gardens"
    let stops = await planner.value
    print(stops ?? [])  // ["Home", "Park", "School"]
    // snippet.hide
    precondition(stops == ["Home", "Park", "School"])
    precondition(streets[park][Name.self] == "Gardens")
#endif
