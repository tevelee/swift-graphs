import Graphs

/// Reads vertices and edges through collection operations, without naming the type that holds them.
func storedCollections() {
    var network = AdjacencyMatrix()
    let a = network.addVertex()
    let b = network.addVertex()
    let road = network.addEdge(from: a, to: b)!
    let vertices = network.vertices()
    precondition(vertices.contains(b) && vertices.firstIndex(of: b) == 1 && vertices[0] == a)
    precondition(Array(network.edges()) == [road])
    precondition(Array(network.outgoingEdges(of: a)) == [road])
    precondition(Array(network.incomingEdges(of: b)) == [road])
    precondition(network.vertexIndex().descriptors.firstIndex(of: b) == 1)
    precondition(network.weakNeighborIndex()[b].map(Array.init) == [a])

    var store = OrderedEdgeStorage<String>()
    let bridge = store.addEdge(from: "A", to: "B")
    precondition(Array(store.outgoingEdges(of: "A")) == [bridge] && store.edges().contains(bridge))

    let snapshot = network.snapshot()
    precondition(snapshot.vertices().count == 2 && Array(snapshot.edges()) == [road])
    #if FULL
        let grid = GridGraph(width: 2, height: 2, allowedDirections: .orthogonal)
        precondition(grid.allowedDirections.contains(.up) && !grid.allowedDirections.contains(.upLeft))
        #if !RELEASED_0_12_0
            let makeGrid: (Int, Int, UniqueElements<GridDirection>) -> GridGraph = GridGraph.init(width:height:allowedDirections:)
            let moves: UniqueElements<GridDirection> = [.down, .right]
            let board = makeGrid(2, 2, moves)
            let rooms = GridGraph.cells(in: ["..", ".#"], allowedDirections: moves) { $0 == "." }
            let start = GridGraph.Vertex(x: 0, y: 0)
            precondition(board.allowedDirections == moves)
            precondition(rooms.outgoingEdges(of: start).map(\.destination) == board.outgoingEdges(of: start).map(\.destination))
        #endif
    #endif
    print("Verified \(#function)")
}
