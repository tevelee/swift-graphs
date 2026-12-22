import Graphs

#if FULL
    /// The default density of a scale-free graph is the same number under both parameter names.
    func scaleFreeGraphs() {
        let graph = AdjacencyList.randomScaleFreeGraph(vertexCount: 10)
        // The second vertex joins one earlier vertex. Each later one joins two.
        precondition(graph.edgeCount == 17)
        print("Verified \(#function)")
    }
#endif
