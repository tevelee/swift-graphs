// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    var roads = KeyedGraph<String, Void, Void>()
    roads["A"] = ()
    roads["B"] = ()
    roads.addEdge(from: "A", to: "B", value: ())

    precondition(roads.shortestPath(from: "B", to: "A") == nil)
    precondition(Array(roads.predecessors(of: "B")) == ["A"])
    precondition(roads.isConnected() && roads.connectedComponents().componentCount == 1)
    precondition(roads.stronglyConnectedComponents().componentCount == 2)

    let trail = roads.undirected()
    precondition(trail.shortestPath(from: "B", to: "A")?.vertices == ["B", "A"])
    precondition(trail.edgeCount == 1 && !trail.isCyclic())
    precondition(roads.reversed().shortestPath(from: "A", to: "B") == nil)
    precondition(roads.reachableVertices(from: "B") == ["B"])
    print("Reachable from B on foot", trail.reachableVertices(from: "B").sorted())
// snippet.hide
#endif
