// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    let streets = WeightedGraph<String, UInt> {
        for (a, b, minutes) in [
            ("Depot", "Bakery", 7), ("Bakery", "School", 4), ("School", "Park", 3),
            ("Park", "Depot", 6), ("Bakery", "Park", 5), ("School", "Museum", 2),
        ] as [(String, String, UInt)] {
            (a, b, minutes)
            (b, a, minutes)
        }
    }

    // Start and end at the depot. The order of the deliveries does not matter.
    let round = streets.shortestRoute(from: "Depot", to: "Depot", visiting: ["Museum", "Bakery", "Park"], weight: .value)!
    print(round.stops.joined(separator: " → "), round.cost)

    // Without a destination, the day ends at whichever stop is best.
    let oneWay = streets.shortestRoute(from: "Depot", visiting: ["Museum", "Bakery", "Park"], weight: .value)!
    print(oneWay.stops.joined(separator: " → "), oneWay.cost)
    // snippet.hide
    precondition(round.cost == 24 && round.isOptimal)
    precondition(round.path.vertices.count == 7)
    precondition(oneWay.cost == 17 && oneWay.stops.last == "Museum")
#endif
