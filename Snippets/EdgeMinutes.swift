// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    enum Minutes: EdgeProperty {
        static let defaultValue: UInt = 1
    }

    enum Name: EdgeProperty {
        static let defaultValue = "Unnamed street"
    }

    var streets = AdjacencyList()
    let home = streets.addVertex()
    let park = streets.addVertex()
    let school = streets.addVertex()

    streets.addEdge(from: home, to: school) {
        $0[Name.self] = "High Street"
        $0[Minutes.self] = 8
    }
    streets.addEdge(from: home, to: park) {
        $0[Name.self] = "Oak Lane"
        $0[Minutes.self] = 3
    }
    streets.addEdge(from: park, to: school) { $0[Name.self] = "Park Walk" }

    let route = streets.shortestPath(from: home, to: school, weight: .property(Minutes.self))
    if let route {
        let names = route.edges.map(streets.edgeMap(of: Name.self))
        let minutes = route.total(using: streets.edgeMap(of: Minutes.self))
        print(names.joined(separator: " → "))  // Oak Lane → Park Walk
        print(minutes)  // 4
    }
    enum RushHourMinutes: EdgeProperty {
        static let defaultValue: UInt = 1
    }
    let rushHour = streets.withEdgeProperty(for: RushHourMinutes.self) { edge, base in
        base[edge][Minutes.self] * 2
    }
    // snippet.hide
    precondition(route?.total(using: rushHour.edgeMap(of: RushHourMinutes.self)) == 8)
    precondition(route?.total(using: streets.edgeMap(of: Minutes.self)) == 4)
    precondition(route?.edges.map(streets.edgeMap(of: Name.self)) == ["Oak Lane", "Park Walk"])
    precondition(route?.edges.map { streets[$0][Name.self] } == ["Oak Lane", "Park Walk"])
    precondition(route?.edges.map { streets[$0][Minutes.self] } == [3, 1])
#endif
