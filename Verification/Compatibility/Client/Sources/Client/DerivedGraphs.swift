import Graphs

/// Core can list the steps of a derived graph by hand. The built-in graphs need the DerivedGraphs trait.
func derivedGraphs() {
    let line = InlineGraph(edges: [(0, 1), (1, 2)])
    let start = Pair(0, 0)
    let grid = LazyIncidenceGraph { (place: Pair<Int, Int>) in
        line.successors(of: place.first).map { Pair($0, place.second) } + line.successors(of: place.second).map { Pair(place.first, $0) }
    }
    precondition(grid.shortestDistance(from: start, to: Pair(2, 2), using: .bfs()) == 4)
    #if !CORE
        let cartesian = CartesianProductGraph(left: line, right: line)
        precondition(cartesian.shortestDistance(from: start, to: Pair(2, 2), using: .bfs()) == 4)
        precondition(StrongProductGraph(left: line, right: line).shortestDistance(from: start, to: Pair(2, 2), using: .bfs()) == 2)
        precondition(TensorProductGraph(left: line, right: line).edgeCount == 4)
        precondition(cartesian.edgeCount == 12)
        precondition(LexicographicProductGraph(left: line, right: line).outDegree(of: start) == 4)
        var matrix = AdjacencyMatrix()
        let a = matrix.addVertex()
        let b = matrix.addVertex()
        matrix.addEdge(from: a, to: b)
        let missing: ComplementGraphView = matrix.complement()
        precondition(missing.edges().map(\.source) == [b] && missing.complement().edgeCount == 1)

        // The second step needs the ticket from the first.
        let trip = line.expanded(initialState: false) { hasTicket, edge in edge.source == 0 || hasTicket ? true : nil }
        let route = trip.shortestPath(from: trip.start(at: 0), until: { $0.vertex == 2 }, using: .bfs())
        precondition(route?.vertices.map(\.state) == [false, true, true])
        precondition(route?.edges.map(\.edge.destination) == [1, 2])
    #endif
    print("Verified \(#function)")
}
