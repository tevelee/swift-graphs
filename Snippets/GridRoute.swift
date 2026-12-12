// snippet.hide
#if compiler(<6.2) || (GridGraph && Pathfinding)
    // snippet.show
    import Graphs

    let map = ["S..#..", "##.#..", "...#..", ".###.#", ".....E"]
    let grid = GridGraph.cells(in: map) { $0 != "#" }
    let goal = GridGraph.Vertex(x: 5, y: 4)
    let route = grid.shortestPath(
        from: .init(x: 0, y: 0),
        to: goal,
        using: .aStar(weight: .unit, heuristic: .manhattanDistance(to: goal))
    )
    if let route {
        print(route.edges.count)  // 13
    }
    // snippet.hide
    precondition(route?.edges.count == 13)
#else
    print("Run swift run --traits GridGraph,Pathfinding GridRoute")
#endif
