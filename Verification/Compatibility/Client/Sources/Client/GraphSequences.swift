import Graphs

/// Reads the sequences that graphs and views build, and starts over by asking the graph again.
func graphSequences() {
    let network = WeightedGraph<Int, Int> {
        (0, 1, 5)
        (1, 2, 5)
    }
    #if !RELEASED_0_12_0
        _ = DepthFirstSearchVisits<InlineGraph<Int, SimpleEdge<Int>>>.Visit.self
        #if !CORE
            typealias Network = WeightedGraph<Int, UInt>
            _ = DijkstraVisits<Network, UInt>.Visit.self
            _ = AStarVisits<Network, UInt, UInt, UInt>.Visit.self
            _ = UniformCostSearchVisits<Network, UInt>.Visit.self
            _ = Yen<Network, UInt>.Candidate.self
            _ = ContractionHierarchySnapshot<Int, UInt>.EncodedShortcut.self
        #endif
    #endif
    func checkRows<Edges: Collection>(_ graph: LazyIncidenceGraph<Int, SimpleEdge<Int>, Edges>) {
        let copy = graph.materialize(from:)
        precondition(copy(0).edgeCount == 2)
        precondition(graph.materialize(from: 0, using: .bfs()).vertexCount == 3)
        precondition(graph.outgoingEdges(of: 0).count == 1)
        let listed = graph.withVertices(0 ... 2)
        precondition(listed.vertexCount == 3 && listed.outDegree(of: 2) == 0)
    }
    let line = LazyIncidenceGraph { (vertex: Int) in vertex < 2 ? [vertex + 1] : [] }
    let first: LazyMapCollection<[Int], SimpleEdge<Int>> = line.edgeProvider(0)
    precondition(first.first?.destination == 1)
    checkRows(line)
    #if !RELEASED_0_12_0
        let stream = LazyIncidenceGraph(neighbors: line.successors)
        precondition(stream.materialize(from: 0).edgeCount == 2)
    #endif

    let twoWay = network.undirected()
    precondition(Array(twoWay.outgoingEdges(of: 1)).count == 2 && Array(twoWay.edges()).count == 2)

    #if !CORE
        let roads = InlineGraph(edges: [(0, 1), (1, 2)])
        let rails = InlineGraph(edges: [("a", "b")])

        let grid = CartesianProductGraph(left: roads, right: rails)
        var corners = grid.vertices().makeIterator()
        let start = corners.next()!
        precondition(Array(grid.vertices()).count == 6 && Array(grid.edges()).count == 7)
        precondition(Array(grid.outgoingEdges(of: start)).count == 2)

        let missing = network.complement()
        precondition(Array(missing.outgoingEdges(of: 2)).count == 2)

        var paths = roads.allPaths(from: 0, to: 2).makeIterator()
        precondition(paths.next()?.vertices == [0, 1, 2] && paths.next() == nil)
    #endif
    #if FULL
        let ring = CycleGraph(vertexCount: 4)
        var arcs = ring.edges().makeIterator()
        precondition(arcs.next() != nil && Array(ring.edges()).count == 4)
        precondition(Array(ring.adjacentVertices(of: 3)) == Array(ring.outgoingEdges(of: 3)).compactMap { ring.destination(of: $0) })
    #endif
    print("Verified \(#function)")
}
