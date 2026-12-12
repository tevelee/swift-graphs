// snippet.hide
#if compiler(<6.2) || (Connectivity && Pathfinding)
    // snippet.show
    import Graphs

    let next = LazyIncidenceGraph { (v: String) in v == "compile" ? ["link"] : [] }
    let tasks = next.withVertices(["compile", "link", "lint"])
    let groups = tasks.stronglyConnectedComponents(using: .tarjan())
    let listed = tasks.snapshot()
    let path = listed.shortestPath(from: "compile", to: "link", using: .bellmanFord(weight: .uniform(1)))
    print(groups.componentCount)  // 3
    if let path { print(path.vertices) }  // ["compile", "link"]
    // snippet.hide
    precondition(tasks.topologicalSort().isValid)
    precondition(groups.componentCount == 3)
    precondition(path?.edges.count == 1)
#endif
