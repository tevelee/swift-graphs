// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    // A directed road network. Weights are travel times in minutes.
    let roads = WeightedGraph<String, UInt> {
        ("Home", "Express", 4)
        ("Express", "Office", 6)
        ("Home", "Cafe", 2)
        ("Cafe", "Office", 16)
        ("Home", "Park", 6)
        ("Park", "Office", 5)
        ("Office", "Depot", 1)
    }
    let chargers: Set = ["Cafe", "Park", "Depot"]

    // Which chargers are closest to home? Stop after the first two hits.
    let nearby = roads.search(from: "Home", using: .dijkstra(weight: .value).withinCost(15))
        .lazy.filter { chargers.contains($0.currentVertex) }
        .prefix(2)
    let closest = Array(nearby.map { ($0.currentVertex, $0.settledDistance) })
    precondition(closest.map { $0.0 } == ["Cafe", "Park"])
    for (stop, time) in closest { print("\(stop) is \(time) minutes away.") }

    // Which charger adds the least time on the way to work?
    // The two searches advance as needed. Each keeps its own distances.
    // This example uses small integer weights whose sums fit in UInt.
    let fromHome = roads.search(from: "Home", using: .dijkstra(weight: .value)).settledPaths()
    let toWork = roads.reversed().search(from: "Office", using: .dijkstra(weight: .value))
        .settledPaths()
    if let direct = fromHome.distance(to: "Office") {
        let detours = chargers.compactMap { stop -> (String, UInt)? in
            guard let a = fromHome[stop], let b = toWork[stop] else { return nil }
            return (stop, a + b - direct)
        }.sorted { $0.1 < $1.1 }
        // Depot is reachable from home, but has no route back to the office.
        precondition(detours.map { $0.0 } == ["Park", "Cafe"])
        precondition(detours.map { $0.1 } == [1, 8])
        for (stop, extra) in detours { print("Via \(stop) adds \(extra) min.") }
    }

    // For many drivers, share one search running backwards from every charger.
    let nearest = roads.reversed().search(fromAnyOf: chargers, using: .dijkstra(weight: .value))
        .settledPaths()
    precondition(nearest.origin(of: "Home") == "Cafe")
    precondition(nearest.origin(of: "Office") == "Depot")
    for origin in ["Home", "Office"] {
        if let charger = nearest.origin(of: origin) {
            print("The nearest charger from \(origin) is \(charger).")
        }
    }

    // Pick a meeting point that minimizes the longer trip.
    // Each row in this small travel-time matrix shares a search with later queries.
    let travelers = ["Home", "Express"].map {
        roads.search(from: $0, using: .dijkstra(weight: .value)).settledPaths()
    }
    let meetings = ["Cafe", "Office", "Depot"].compactMap { place -> (String, UInt)? in
        let times = travelers.compactMap { $0[place] }
        guard times.count == travelers.count, let latest = times.max() else { return nil }
        return (place, latest)
    }
    let meeting = meetings.min { $0.1 < $1.1 }
    precondition(meeting?.0 == "Office" && meeting?.1 == 10)
// snippet.hide
#endif
