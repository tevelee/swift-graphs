// snippet.hide
#if compiler(<6.2) || Routing
    // snippet.show
    import Graphs

    // The express service takes six minutes but costs more than the local trains.
    typealias Trains = WeightedGraph<String, UInt>
    let trains = Trains {
        ("Home", "Office", 6)
        ("Home", "Market", 4)
        ("Market", "Office", 4)
        ("Home", "Park", 5)
        ("Park", "Office", 5)
    }
    let fare = CostDefinition<Trains, UInt>.edge { edge in
        switch trains[edge] {
            case 6: return 10
            case 4: return 3
            default: return 4
        }
    }

    // Minimize each criterion independently. The Park option loses on both.
    let options = trains.paretoPaths(
        from: "Home",
        to: "Office",
        using: .multiObjectiveDijkstra(minimizing: .value, fare)
    )
    precondition(options.map(\.costs) == [[6, 10], [8, 6]])

    // Minimize the longest single leg, even if the whole trip takes longer.
    let shortLegs = trains.shortestPath(from: "Home", to: "Office", using: .minimax(weight: .value))
    precondition(shortLegs?.vertices == ["Home", "Market", "Office"])

    // Share an index across A* queries for different destinations.
    let index = trains.landmarks(["Home", "Office"], weight: .value)
    let estimate = index.heuristic(to: "Office")
    let solutions = trains.pathSolutions(from: "Home", to: "Office", using: .anytimeAStar(weight: .value, heuristic: estimate))
    for solution in solutions {
        print(solution.path.vertices, solution.cost, solution.isOptimal)
    }

    // Close the direct service in the planner, keeping the base timetable intact.
    let planner = trains.planner(from: "Home", to: "Office", using: .dStarLite(weight: .value))
    precondition(planner.distance() == 6)
    if let express = planner.path()?.edges.first {
        planner.setCost(nil, for: express)
        precondition(planner.distance() == 8)
        planner.moveStart(to: "Market")
        precondition(planner.distance() == 4)
        planner.restoreCost(for: express)
    }

    let field = trains.flowField(toward: ["Office", "Park"], using: .dijkstra(weight: .value))
    precondition(field.nextStep(from: "Home") == "Park")
    let service = field.nextEdge(from: "Home")
    precondition(service.map { trains[$0] } == 5)
    let saved = trains.shortestPaths(from: "Home", using: .dijkstra(weight: .value).recordingAllPredecessors())
    let optimal = saved.predecessorSubgraph(to: "Office", in: trains)
    precondition(optimal?.edgeCount == 1)
// snippet.hide
#endif
