// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    let trains = WeightedGraph<String, UInt>(vertices: ["Island"]) {
        ("Center", "Airport", 45)
        ("Center", "Junction", 10)
        ("Junction", "Airport", 15)
    }

    let routes = trains.search(from: "Center", using: .dijkstra(weight: .value))
        .settledPaths()

    precondition(routes.distance(to: "Junction") == 10)
    precondition(!routes.hasReached("Airport"))
    precondition(routes.distance(to: "Airport") == 25)

    let paths = routes.paths().memoized(capacity: 8)
    precondition(paths["Airport"]?.vertices == ["Center", "Junction", "Airport"])
    precondition(paths["Airport"]?.edges.count == 2)  // Reads the cached path.
    // snippet.hide
    precondition(paths["Island"] == nil)

    let saved = trains.shortestPaths(from: "Center", using: .dijkstra(weight: .value))
    let schedule = saved.bound(to: trains)
    precondition(schedule.distance(to: "Airport") == .finite(25))
    precondition(schedule.path(to: "Airport")?.vertices == paths["Airport"]?.vertices)
    precondition(schedule.tree()?.vertexCount == 3)
    precondition(saved.distanceMap["Island"] == .infinite)
    precondition(saved.distanceMap["Unknown"] == nil)
    precondition(saved.predecessorMap["Center"] == nil)
    let times = schedule.distanceMap
    let arrivals = schedule.predecessorMap
    precondition(times["Island"] == .infinite)
    precondition(times["Museum"] == nil)
    precondition(arrivals["Airport"].flatMap { trains.source(of: $0) } == "Junction")
    precondition(arrivals["Center"] == nil)
    precondition(paths["Airport"]?.total(using: trains.costs(.value)) == 25)

    let trips = trains.vertexMap { origin in
        trains.search(from: origin, using: .dijkstra(weight: .value))
            .settledPaths().paths().memoized(capacity: 8)
    }.memoized(capacity: 4)
    precondition(trips["Center"]["Airport"]?.edges.count == 2)
    precondition(trips["Junction"]["Airport"]?.edges.count == 1)
    trips["Center"].invalidate("Airport")
    trips.invalidate("Center")
    trips.invalidate()
#endif
