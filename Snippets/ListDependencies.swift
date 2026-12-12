// snippet.hide
#if compiler(<6.2) || (Connectivity && Pathfinding)
    // snippet.show
    import Graphs

    let next = LazyIncidenceGraph { (v: String) in v == "compile" ? ["link"] : [] }
    let tasks = next.withVertices(["compile", "link", "lint"])
    precondition(tasks.topologicalSort().isValid)
    let groups = tasks.stronglyConnectedComponents(using: .tarjan())
    precondition(groups.componentCount == 3)
    let listed = tasks.snapshot()
    let path = listed.shortestPath(from: "compile", to: "link", using: .bellmanFord(weight: .uniform(1)))
    precondition(path?.edges.count == 1)
// snippet.hide
#endif
