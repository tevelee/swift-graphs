// snippet.hide
#if compiler(<6.2) || Connectivity
    // snippet.show
    import Graphs

    var roads = KeyedGraph<String, NoValue, NoValue>()
    roads.addVertex("A")
    roads.addVertex("B")
    roads.addEdge(from: "A", to: "B")

    let trail = roads.undirected()
    print(roads.isConnected())  // true
    print(roads.connectedComponents().componentCount)  // 1
    print(roads.stronglyConnectedComponents().componentCount)  // 2
    if let walk = trail.shortestPath(from: "B", to: "A") {
        print(walk.vertices)  // ["B", "A"]
    }
    // snippet.hide
    precondition(roads.shortestPath(from: "B", to: "A") == nil)
    precondition(Array(roads.predecessors(of: "B")) == ["A"])
    precondition(roads.isConnected() && roads.connectedComponents().componentCount == 1)
    precondition(roads.stronglyConnectedComponents().componentCount == 2)
    precondition(trail.shortestPath(from: "B", to: "A")?.vertices == ["B", "A"])
    precondition(trail.edgeCount == 1 && !trail.isCyclic())
    precondition(roads.reversed().shortestPath(from: "A", to: "B") == nil)
    precondition(roads.reachableVertices(from: "B") == ["B"])
#endif
