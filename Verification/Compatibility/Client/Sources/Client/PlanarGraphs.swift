import Graphs

/// Graphs with few edges are always planar. K₅ and K₃,₃ have at least nine.
private struct FewEdges<G: IncidenceGraph & EdgeListGraph>: PlanarPropertyAlgorithm where G.VertexDescriptor: Hashable {
    typealias Graph = G
    typealias Event = Never

    func isPlanar(in graph: G, observation: AlgorithmObservation<Never>?) -> Bool { graph.edgeCount < 9 }
}

/// Core runs a client's own strategy and reads a rotation system. The built-in algorithms need the Planarity trait.
func planarGraphs() {
    let square = InlineGraph(edges: [(0, 1), (1, 2), (2, 3), (3, 0)])
    precondition(square.isPlanar(using: FewEdges()))
    let rotation = PlanarEmbedding(rotationSystem: [0: [1, 3], 1: [2, 0], 2: [3, 1], 3: [0, 2]])
    precondition(rotation.isValid && rotation.faceCount == 2)
    #if !CORE
        precondition(square.isPlanar() && square.satisfiesPlanarEdgeBound())
        precondition(square.isPlanar(using: .leftRight()) && square.isPlanar(using: .eulerFormula()))
        precondition(square.planarEmbedding(using: .leftRight()).embedding?.faceCount == 2)
        precondition(square.planarDrawing(using: .chrobakPayne())?.positions.count == 4)
        precondition(rotation.straightLineDrawing()?.positions.count == 4)
        let utilities = InlineGraph(edges: (0 ..< 3).flatMap { house in (3 ..< 6).map { (house, $0) } })
        precondition(!utilities.isPlanar() && utilities.planarDrawing() == nil)
        precondition(utilities.planarEmbedding().kuratowskiSubgraph != nil)
    #endif
    print("Verified \(#function)")
}
