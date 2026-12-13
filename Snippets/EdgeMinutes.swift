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

    extension EdgePropertyValues {
        var name: String {
            get { self[Name.self] }
            set { self[Name.self] = newValue }
        }

        var minutes: UInt {
            get { self[Minutes.self] }
            set { self[Minutes.self] = newValue }
        }
    }

    var streets = AdjacencyList()
    let home = streets.addVertex()
    let park = streets.addVertex()
    let school = streets.addVertex()

    streets.addEdge(from: home, to: school) {
        $0.name = "High Street"
        $0.minutes = 8
    }
    streets.addEdge(from: home, to: park) {
        $0.name = "Oak Lane"
        $0.minutes = 3
    }
    streets.addEdge(from: park, to: school) { $0.name = "Park Walk" }

    let route = streets.shortestPath(from: home, to: school, weight: .property(\.minutes))
    if let route {
        let names = route.edges.map(streets.edgeMap(of: \.name))
        let minutes = route.total(using: streets.edgeMap(of: \.minutes))
        print(names.joined(separator: " → "))  // Oak Lane → Park Walk
        print(minutes)  // 4
    }
    // snippet.hide
    precondition(route?.total(using: streets.edgeMap(of: \.minutes)) == 4)
    precondition(route?.edges.map(streets.edgeMap(of: \.name)) == ["Oak Lane", "Park Walk"])
    precondition(route?.edges.map { streets[$0][Name.self] } == ["Oak Lane", "Park Walk"])
    precondition(route?.edges.map { streets[$0][Minutes.self] } == [3, 1])
#endif
