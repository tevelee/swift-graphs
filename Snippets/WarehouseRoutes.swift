// snippet.hide
#if compiler(<6.2) || (GridGraph && Pathfinding)
    // snippet.show
    import Graphs

    let floor = GridGraph(width: 5, height: 4)
    let dock = GridGraph.Vertex(x: 0, y: 0)
    let shelf = GridGraph.Vertex(x: 4, y: 3)

    // A cart follows grid edges. A free-moving robot can drive straight across.
    let cart = floor.shortestPath(from: dock, to: shelf, using: .jumpPointSearch())
    let robot = floor.waypoints(from: dock, to: shelf, using: .thetaStar())
    precondition(cart?.edges.count == 7)
    precondition(robot == [dock, shelf])

    // Two carts exchange places. Each move or wait takes one tick.
    let trips = [(from: dock, to: shelf), (from: shelf, to: dock)]
    let schedules = floor.agentSchedules(for: trips, using: .conflictBasedSearch(maximumSteps: 8))
    precondition(schedules?.map { $0.count - 1 } == [7, 7])
// snippet.hide
#endif
