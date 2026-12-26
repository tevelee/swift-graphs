import Graphs

private struct Crew: IntegerBasedColor {
    let number: Int
    init(integerValue value: Int) { number = value }
    var integerValue: Int { number }
}

/// Asks about single vertices and colors under the names that the later releases use.
func vertexQueries() {
    let tree = InlineGraph(edges: [(0, 1), (0, 2), (2, 3)]).rooted(at: 0)!
    precondition(tree.contains(vertex: 3) && !tree.contains(vertex: 4))
    precondition(tree.isPendant(vertex: 3) && !tree.isPendant(vertex: 0) && tree.isLeaf(3))
    let island = InlineGraph(edges: [(0, 1), (1, 0)]).indexingIncomingEdges().undirected()
    precondition(!island.isPendant(vertex: 0))
    precondition(Array(tree.vertices()).count == 4)

    // A palette that always has a color keeps its initializer. An optional accepts both releases.
    let color: NamedColor? = NamedColor(integerValue: 1)
    precondition(color == .green && Crew(integerValue: 7).integerValue == 7)
    print("Verified \(#function)")
}
