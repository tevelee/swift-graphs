import Graphs

#if FULL
    /// The original factory calls still construct fresh graphs.
    func randomModels() {
        let complete = AdjacencyList.randomGraph(vertexCount: 4, using: .erdosRenyi(edgeProbability: 1))
        let empty = AdjacencyList.randomGraph(vertexCount: 4, using: .independentEdges { _, _ in 0 })
        let ring = AdjacencyList.randomGraph(vertexCount: 4, using: .wattsStrogatz(averageDegree: 2, rewiringProbability: 0))
        let preferential = BarabasiAlbert<AdjacencyList>.barabasiAlbert
        let growing = AdjacencyList.randomGraph(vertexCount: 4, using: preferential(2))
        precondition(complete.edgeCount == 6 && empty.edgeCount == 0)
        precondition(ring.edgeCount == 4 && growing.vertexCount == 4)
        print("Verified \(#function)")
    }
#endif
