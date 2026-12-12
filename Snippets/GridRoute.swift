// snippet.hide
#if compiler(<6.2) || (GridGraph && Pathfinding)
    // snippet.show
    import Graphs

    let grid = GridGraph(width: 10, height: 10)
    let goal = GridGraph.Vertex(x: 9, y: 9)
    let route = grid.shortestPath(
        from: .init(x: 0, y: 0),
        to: goal,
        using: .aStar(weight: .unit, heuristic: .manhattanDistance(to: goal))
    )
    if let route {
        print(route.edges.count)  // 18
    }
    // snippet.hide
    precondition(route?.edges.count == 18)
#else
    print("Run swift run --traits GridGraph,Pathfinding GridRoute")
#endif
