#if FULL
    import Graphs

    func distanceMetrics() {
        let roads = WeightedGraph<String, UInt> {
            ("A", "B", 4)
            ("B", "C", 2)
            ("C", "A", 1)
            ("A", "C", 9)
        }
        let metrics = roads.distanceMetrics
        let travel = metrics.eccentricities(weight: .value)
        precondition(travel.isComplete && travel.center == ["B"] && travel.periphery == ["A"])
        precondition(travel.radius == .finite(3) && travel.diameter == .finite(6))
        precondition(metrics.radius(weight: .value) == travel.radius)
        precondition(metrics.diameter(weight: .value) == travel.diameter)
        precondition(metrics.eccentricity(of: "A", weight: .value) == travel["A"])

        let hops = metrics.eccentricities(using: .bfs())
        precondition(hops.isComplete && hops.radius == .finite(1) && hops.diameter == .finite(2))
        precondition(metrics.radius(using: .bfs()) == hops.radius)
        precondition(metrics.diameter(using: .bfs()) == hops.diameter)
        precondition(metrics.eccentricity(of: "A", using: .bfs()) == .finite(1))
        print("Verified \(#function)")
    }
#endif
