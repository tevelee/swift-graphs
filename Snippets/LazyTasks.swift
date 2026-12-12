// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    let tasks = LazyIncidenceGraph { (task: String) in task == "compile" ? ["link"] : [] }
    precondition(tasks.unweightedDistance(from: "compile", to: "link") == 1)

    let project = tasks.withVertices(["link", "lint", "compile"])
    let order = project.topologicalSort()
    precondition(order.isValid && order.sortedVertices.count == 3)
// snippet.hide
#endif
