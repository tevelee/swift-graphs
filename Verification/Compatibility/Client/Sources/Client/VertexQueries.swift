import Graphs

private struct Crew: IntegerBasedColor {
    let number: Int
    init(integerValue value: Int) { number = value }
    var integerValue: Int { number }
}

/// Asks about single vertices and colors under the names that the later releases use.
func vertexQueries() {
    let tree = InlineGraph(edges: [(0, 1), (0, 2), (2, 3)]).rooted(at: 0)!
    #if !RELEASED_0_12_0
        func hasVertex<G: VertexListGraph & EdgeListGraph>(_ graph: G, _ vertex: G.VertexDescriptor) -> Bool
        where G.VertexDescriptor: Equatable, G.EdgeDescriptor: Equatable {
            let contains = graph.contains
            return contains(vertex)
        }
        precondition(hasVertex(tree, 3) && !hasVertex(tree, 4))
    #endif
    precondition(tree.contains(vertex: 3) && !tree.contains(vertex: 4))
    let island = InlineGraph(edges: [(0, 1), (1, 0)]).indexingIncomingEdges().undirected()
    #if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
        precondition(tree.isLeaf(vertex: 3) && !tree.isLeaf(vertex: 0) && !island.isLeaf(vertex: 0))
    #else
        precondition(tree.isLeaf(3) && !tree.isLeaf(0) && !island.isLeaf(0))
        precondition(tree.isSource(0) && tree.isSink(3) && !tree.isIsolated(0))
    #endif
    precondition(Array(tree.vertices()).count == 4)

    // A palette that always has a color keeps its initializer. An optional accepts both releases.
    let color: NamedColor? = NamedColor(integerValue: 1)
    precondition(color == .green && Crew(integerValue: 7).integerValue == 7)
    print("Verified \(#function)")
}
