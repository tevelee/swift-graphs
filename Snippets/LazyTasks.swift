// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    let tasks = LazyIncidenceGraph { (task: String) in task == "compile" ? ["link"] : [] }

    let project = tasks.withVertices(["link", "lint", "compile"])
    let order = project.topologicalSort()
    if order.isValid { print(order.sortedVertices) }
    // snippet.hide
    precondition(tasks.unweightedDistance(from: "compile", to: "link") == 1)
    precondition(order.isValid && order.sortedVertices.count == 3)
#endif
