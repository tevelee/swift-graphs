import Graphs

/// A strategy of the client's own that serves both releases, because it has the requirement under both names.
private struct LargestFirst: VertexOrderingAlgorithm {
    typealias Graph = InlineGraph<Int, SimpleEdge<Int>>
    typealias Event = Never
    func vertexOrder(in graph: Graph, observation: AlgorithmObservation<Event>?) -> [Int] { graph.vertices().sorted(by: >) }
    func orderVertices(in graph: Graph, observation: AlgorithmObservation<Event>?) -> [Int] { vertexOrder(in: graph, observation: observation) }
}

/// Reads colors, cliques, communities and a vertex order, each from a query with the name of its result.
func queryNames() {
    let friends = InlineGraph(edges: [(0, 1), (1, 2), (0, 2), (2, 3)])
    precondition(LargestFirst().vertexOrder(in: friends) == [3, 2, 1, 0])
    #if FULL
        let mutual = friends.indexingIncomingEdges().undirected()
        precondition(mutual.coloring().colorCount == 3 && mutual.coloring(using: .dsatur()).isProper)
        var colors = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        precondition(mutual.coloring(storingIn: &colors).colorCount == 3 && colors[0] != colors[1])
        precondition(mutual.coloring(storingIn: &colors, using: .greedy()).isProper)
        precondition(mutual.cliques().maximumCliqueSize == 3 && mutual.cliques(using: .bronKerbosch()).cliques.count == 2)
        precondition(mutual.communities().communities.joined().sorted() == [0, 1, 2, 3])
        precondition(!mutual.communities(using: .louvain()).communities.isEmpty)
        precondition(Set(mutual.vertexOrder().orderedVertices) == [0, 1, 2, 3])
        precondition(friends.vertexOrder(using: LargestFirst()).orderedVertices == [3, 2, 1, 0])
        precondition(BronKerbosch().cliques(in: mutual).cliques.count == 2)
        precondition(DSatur().coloring(in: mutual).colorCount == 3)
    #endif
    print("Verified \(#function)")
}
