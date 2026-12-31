// snippet.hide
#if compiler(<6.2) || (Pathfinding && Connectivity)
    // snippet.show
    import Graphs

    let roads = WeightedGraph<String, UInt>(vertices: ["X"]) {
        ("A", "B", 1)
        ("B", "C", 1)
        ("A", "C", 9)
    }
    let trails = roads.undirected()
    if let path = trails.shortestPath(from: "C", to: "A", weight: .value) {
        let region = trails.induced(by: path.vertices)
        let route = trails.induced(byEdges: path.edges)
        let spanning = trails.retainingEdges(path.edges)

        print(region.edgeCount)  // 3
        print(route.edgeCount)  // 2
        print(spanning.connectedComponents().componentCount)  // 2
        // snippet.hide
        precondition(path.vertices == ["C", "B", "A"])
        precondition(region.vertexCount == 3 && region.edgeCount == 3)
        precondition(route.vertexCount == 3 && route.edgeCount == 2)
        precondition(spanning.vertexCount == 4 && spanning.edgeCount == 2)
        precondition(route.isTree() && !spanning.isTree())
        precondition(spanning.connectedComponents().componentCount == 2)
        precondition(route.shortestPath(from: "A", to: "C", weight: .value)?.vertices == ["A", "B", "C"])
        // snippet.show
    }
    // snippet.hide
    else {
        preconditionFailure("Expected a route from C to A")
    }
#endif
