import Graphs

/// Asks for a direction explicitly, so the answers do not depend on which neighbors `adjacentVertices(of:)` includes.
func neighborDirection() {
    func reachable<G: AdjacencyGraph>(from vertex: G.VertexDescriptor, in graph: G) -> [G.VertexDescriptor] {
        Array(graph.adjacentVertices(of: vertex))
    }

    let roads = WeightedGraph<String, UInt> {
        ("A", "B", 2)
        ("B", "C", 3)
    }
    // A has no incoming road, so both releases list only B.
    precondition(reachable(from: "A", in: roads) == ["B"])
    precondition(Array(roads.successors(of: "B")) == ["C"])
    precondition(Array(roads.predecessors(of: "B")) == ["A"])
    precondition(Array(roads.weakNeighbors(of: "B")) == ["C", "A"])

    var grid = AdjacencyMatrix()
    let a = grid.addVertex()
    let b = grid.addVertex()
    grid.addEdge(from: a, to: b)
    precondition(reachable(from: a, in: grid) == [b])
    precondition(Array(grid.weakNeighbors(of: b)) == [a])
    print("Verified \(#function)")
}
