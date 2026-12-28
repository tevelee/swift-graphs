import Graphs

/// Every pair of places is connected, so a round trip exists.
private struct CompleteCondition<G: BidirectionalGraph & VertexListGraph>: DiracPropertyAlgorithm, OrePropertyAlgorithm
where G.VertexDescriptor: Hashable {
    typealias Graph = G
    typealias Event = Never

    private func isComplete(_ graph: G) -> Bool {
        graph.vertices().allSatisfy { Set(graph.successors(of: $0)).subtracting([$0]).count == graph.vertexCount - 1 }
    }

    func satisfiesDirac(in graph: G, observation: AlgorithmObservation<Never>?) -> Bool { isComplete(graph) }
    func satisfiesOre(in graph: G, observation: AlgorithmObservation<Never>?) -> Bool { isComplete(graph) }
}

/// A client can run its own condition in every configuration. The built-in ones need the Advanced trait.
func hamiltonianConditions() {
    let triangle = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (1, 0), (2, 1), (0, 2)]).indexingIncomingEdges()
    func check<S: DiracPropertyAlgorithm & OrePropertyAlgorithm>(_ condition: S, _ graph: S.Graph) {
        precondition(condition.satisfiesDirac(in: graph) && condition.satisfiesOre(in: graph))
    }
    check(CompleteCondition(), triangle)
    #if FULL
        let queries = triangle.hamiltonian
        precondition(queries.satisfiesDirac() && queries.satisfiesOre())
        precondition(queries.satisfiesDirac(using: .standard()) && queries.satisfiesOre(using: .standard()))
        precondition(queries.satisfiesDirac(using: CompleteCondition()))
        precondition(queries.hasCycle() && queries.hasPath())
        precondition(queries.hasCycle(using: .backtracking()) && queries.hasPath(using: .backtracking()))
    #endif
    print("Verified \(#function)")
}
