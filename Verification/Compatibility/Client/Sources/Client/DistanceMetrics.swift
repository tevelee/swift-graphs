#if FULL
    import Graphs

    func distanceMetrics() {
        let roads = WeightedGraph<String, UInt> {
            ("A", "B", 4)
            ("B", "C", 2)
            ("C", "A", 1)
            ("A", "C", 9)
        }
        let travel = roads.eccentricities(weight: .value)
        precondition(travel.isComplete && travel.center == ["B"] && travel.periphery == ["A"])
        precondition(travel.radius == .finite(3) && travel.diameter == .finite(6))
        precondition(roads.radius(weight: .value) == travel.radius)
        precondition(roads.diameter(weight: .value) == travel.diameter)
        precondition(roads.eccentricity(of: "A", weight: .value) == travel["A"])

        let hops = roads.eccentricities(using: .bfs())
        precondition(hops.isComplete && hops.radius == .finite(1) && hops.diameter == .finite(2))
        precondition(roads.radius(using: .bfs()) == hops.radius)
        precondition(roads.diameter(using: .bfs()) == hops.diameter)
        precondition(roads.eccentricity(of: "A", using: .bfs()) == .finite(1))
        print("Verified \(#function)")
    }
#endif
