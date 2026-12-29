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
