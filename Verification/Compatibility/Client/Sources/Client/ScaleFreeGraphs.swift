import Graphs

#if FULL
    /// The default density of a scale-free graph is the same number under both parameter names.
    func scaleFreeGraphs() {
        let graph = AdjacencyList.randomScaleFreeGraph(vertexCount: 10)
        // The second vertex joins one earlier vertex. Each later one joins two.
        precondition(graph.edgeCount == 17)

        let model = BarabasiAlbert<AdjacencyList>.barabasiAlbert(edgesPerVertex: 1)
        var rng = SystemRandomNumberGenerator()
        var pair = AdjacencyList()
        var degrees: [Int] = []
        model.appendRandomGraph(
            into: &pair,
            vertexCount: 2,
            using: &rng,
            observation: .init { event in
                if case .degreeUpdated(_, let degree) = event { degrees.append(degree) }
            }
        )
        precondition(pair.edgeCount == 1 && degrees == [1])
        print("Verified \(#function)")
    }
#endif
