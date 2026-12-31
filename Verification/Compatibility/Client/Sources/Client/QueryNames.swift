import Graphs

/// A strategy of the client's own that serves both releases, because it has the requirement under both names.
private struct LargestFirst: VertexOrderingAlgorithm {
    typealias Graph = IncomingEdgeIndex<InlineGraph<Int, SimpleEdge<Int>>>
    typealias Event = Never
    func vertexOrder(in graph: Graph, observation: AlgorithmObservation<Event>?) -> [Int] { graph.vertices().sorted(by: >) }
    func orderVertices(in graph: Graph, observation: AlgorithmObservation<Event>?) -> [Int] { vertexOrder(in: graph, observation: observation) }
}

/// Runs a strategy itself, without going through the graph.
private func cliqueCount<Strategy: CliqueDetectionAlgorithm>(_ strategy: Strategy, in graph: Strategy.Graph) -> Int {
    strategy.cliques(in: graph).cliques.count
}
private func colorCount<Strategy: ColoringAlgorithm>(_ strategy: Strategy, in graph: Strategy.Graph) -> Int {
    strategy.coloring(in: graph).colorCount
}

/// Reads colors, cliques, communities and a vertex order, each from a query with the name of its result.
func queryNames() {
    let friends = InlineGraph(edges: [(0, 1), (1, 2), (0, 2), (2, 3)]).indexingIncomingEdges()
    precondition(LargestFirst().vertexOrder(in: friends) == [3, 2, 1, 0])
    #if FULL
        let mutual = friends.undirected()
        precondition(mutual.coloring().colorCount == 3 && mutual.coloring(using: .dsatur()).isProper)
        var colors = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        precondition(mutual.coloring(storingIn: &colors).colorCount == 3 && colors[0] != colors[1])
        precondition(mutual.coloring(storingIn: &colors, using: .greedy()).isProper)
        precondition(mutual.cliques().maximumCliques.first?.count == 3 && mutual.cliques(using: .bronKerbosch()).cliques.count == 2)
        #if RELEASED_0_14_0
            let groups = mutual.maximalCliques(using: .bronKerbosch())
        #elseif !RELEASED_0_12_0 && !RELEASED_0_13_0
            let groups = mutual.lazy.cliques(using: .bronKerbosch())
        #endif
        #if !RELEASED_0_12_0 && !RELEASED_0_13_0
            precondition(Array(groups) == mutual.cliques().cliques)
        #endif
        precondition(mutual.communities().communities.joined().sorted() == [0, 1, 2, 3])
        precondition(!mutual.communities(using: .louvain()).communities.isEmpty)
        precondition(Set(mutual.vertexOrder().orderedVertices) == [0, 1, 2, 3])
        precondition(friends.vertexOrder(using: LargestFirst()).orderedVertices == [3, 2, 1, 0])
        precondition(cliqueCount(.bronKerbosch(), in: mutual) == 2)
        precondition(colorCount(.dsatur(), in: mutual) == 3)
    #endif
    print("Verified \(#function)")
}
