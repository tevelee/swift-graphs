import Graphs

/// Separates the first vertex from the rest.
private struct FirstVertexCut<G: IncidenceGraph & VertexListGraph>: MinimumCutAlgorithm
where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
    typealias Graph = G
    typealias Weight = Int
    typealias Event = Never

    func minimumCut(in graph: G, observation: AlgorithmObservation<Never>?) -> MinimumCutResult<G.VertexDescriptor, G.EdgeDescriptor, Int>? {
        let vertices = Array(graph.vertices())
        guard vertices.count > 1 else { return nil }
        let cut = Array(graph.outgoingEdges(of: vertices[0]))
        return MinimumCutResult(cutWeight: cut.count, partitionA: [vertices[0]], partitionB: Set(vertices.dropFirst()), cutEdges: cut)
    }
}

/// A client can run its own strategy in every configuration. The built-in one needs the Optimization trait.
func minimumCuts() {
    let links = WeightedGraph<Int, Int> {
        (0, 1, 1)
        (1, 2, 5)
    }
    let first = FirstVertexCut().minimumCut(in: links, observation: nil)!
    precondition(first.cutWeight == 1 && first.cutEdges.allSatisfy(first.isCutEdge))

    let pipes = InlineGraph(edges: [(0, 1), (1, 0)])
    let a = SimpleEdge(source: 0, destination: 1)
    let b = SimpleEdge(source: 1, destination: 0)
    let saved = MaximumFlowResult(
        flowValue: 3,
        edgeFlows: [a: 3, b: 0],
        residualCapacities: [a: 0, b: 2],
        cutEdges: [a],
        sourceSideVertices: [0],
        sinkSideVertices: [1]
    )
    let residual = saved.residualGraph(in: pipes)
    precondition(residual.edges(from: 1, to: 0).map { residual[$0].capacity } == [3, 2])
    precondition(saved.saturatedEdges(in: pipes) == [a])
    #if FULL
        let cut = links.undirected().minimumCut(weight: .uniform(1))!
        precondition(cut.cutWeight == 1)
        let strategy = StoerWagner<WeightedGraph<Int, Int>, Int>(weight: .value)
        precondition(strategy.minimumCut(in: links, observation: nil) == links.minimumCut(using: .stoerWagner(weight: .value)))
        let solve: (CostDefinition<WeightedGraph<Int, Int>, Int>) -> MinimumCutResult<Int, KeyedEdge<Int>, Int>? = links.minimumCut(weight:)
        var improvements: [Int] = []
        let observed = links.minimumCut(using: .stoerWagner().observing(.cases().minimumCutImproved) { improvements.append($0) })
        precondition(observed == solve(.value) && improvements.last == 1)
        precondition(links.minimumCut(using: FirstVertexCut()) == first)
    #endif
    print("Verified \(#function)")
}
