import Graphs

// The graph supplies incidences and relies on the default array of neighbors.
private struct Stops: IncidenceGraph, AdjacencyGraph {
    typealias VertexDescriptor = Int
    typealias EdgeDescriptor = Int

    func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [1, 1, 0] : [] }
    func source(of edge: Int) -> Int? { 0 }
    func destination(of edge: Int) -> Int? { edge }
}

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
    // A concrete array context used to select a second, eager implementation.
    var pulls = 0
    let lazyRows = LazyIncidenceGraph(neighbors: { (v: Int) in
        [v + 1, v + 1, v].lazy.map { vertex in
            pulls += 1
            return vertex
        }
    })
    #if RELEASED_0_14_0
        let all: [Int] = lazyRows.adjacentVertices(of: 0)
    #else
        let all = Array(lazyRows.adjacentVertices(of: 0))
    #endif
    let expected: [Int] = Stops().adjacentVertices(of: 0)
    precondition(expected == [1, 1, 0] && all == expected && pulls == 3)
    pulls = 0
    var neighbors = lazyRows.adjacentVertices(of: 0).makeIterator()
    precondition(neighbors.next() == 1 && pulls == 1)

    print("Verified \(#function)")
}
