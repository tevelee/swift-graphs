// snippet.hide
#if compiler(<6.2) || Pathfinding
    // snippet.show
    import Graphs

    let trains = WeightedGraph<String, UInt> {
        ("Home", "Junction", 2)
        ("Junction", "Work", 4)
        ("Home", "Work", 12)
    }

    // The connection leaves Junction at minute 5, then at minute 20.
    let trip = trains.earliestArrival(
        from: "Home",
        to: "Work",
        using: .timeDependentDijkstra(departingAt: UInt(3)) { edge, ready in
            if trains.source(of: edge) == "Junction" {
                guard let departure = [UInt(5), 20].first(where: { $0 >= ready }) else { return nil }
                return departure + trains[edge]
            }
            return ready + trains[edge]
        }
    )
    precondition(trip?.time == 9)
    precondition(trip?.path.vertices == ["Home", "Junction", "Work"])

    // For ordinary travel times, reuse one estimate in two different searches.
    let index = trains.landmarks(count: 2, weight: .value)
    let estimate = index.heuristic(to: "Work")
    let route = trains.shortestPath(from: "Home", to: "Work", using: .idaStar(weight: .value, heuristic: estimate))
    precondition(route?.edges.count == 2)

    let options = trains.pathSolutions(from: "Home", to: "Work", using: .araStar(weight: .value, heuristic: estimate))
    precondition(Array(options).last?.cost == 6)

    // Keep the start fixed while a closure changes the route to work.
    let plan = trains.planner(from: "Home", to: "Work", using: .lpaStar(weight: .value))
    precondition(plan.distance() == 6)
    if let connection = route?.edges.last {
        plan.setCost(nil, for: connection)
        precondition(plan.distance() == 12)
    }
// snippet.hide
#endif
