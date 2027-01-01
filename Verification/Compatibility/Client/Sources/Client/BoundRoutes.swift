import Graphs

func boundRoutes() throws {
    func check<G: IncidenceGraph & VertexListGraph>(_ graph: G)
    where G.VertexDescriptor == Int, G.EdgeDescriptor: Equatable {
        #if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
            let saved: SingleSourceShortestPaths<Int, G.EdgeDescriptor, Int> = graph.shortestPaths(from: 0, using: .bfs())
            let bound: BoundPaths<G, Int> = saved.bound(to: graph)
        #else
            let bound: BoundPaths<G, Int> = graph.shortestPaths(from: 0, using: .bfs())
            let saved: SingleSourceShortestPaths<Int, G.EdgeDescriptor, Int> = bound.unbound
        #endif
        let distances = \SingleSourceShortestPaths<Int, G.EdgeDescriptor, Int>.distanceMap
        let arrivals = \SingleSourceShortestPaths<Int, G.EdgeDescriptor, Int>.predecessorMap
        func read<Value>(_ map: some PropertyMap<Int, Value>, at vertex: Int) -> Value { map[vertex] }
        precondition(read(saved[keyPath: distances], at: 2) == .finite(2))
        precondition(read(saved[keyPath: distances], at: 4) == nil)
        precondition(read(saved[keyPath: arrivals], at: 0) == nil)
        guard let route = bound.path(to: 2), let tree: IndexedRootedTree<G> = bound.tree(),
            var copy: KeyedGraph<Int, Int, G.EdgeDescriptor> = bound.makePredecessorGraph()
        else { preconditionFailure("Missing predecessor projection") }

        precondition(read(saved[keyPath: arrivals], at: 2) == route.edges.last)
        precondition(route.vertices == [0, 1, 2])
        precondition(tree.root == 0 && tree.depth(of: 2) == 2)
        precondition(tree.path(to: 2)?.edges == route.edges)
        precondition(copy[2] == 2 && copy[3] == nil)
        let edges = zip(route.vertices, route.vertices.dropFirst()).map { source, destination in
            copy[copy.edge(from: source, to: destination)!]
        }
        precondition(edges == route.edges)
        let reached: Set<Int> = [0, 1, 2]
        precondition(graph.reachableVertices(from: 0, using: .bfs()) == reached)
        precondition(tree.reachableVertices(fromAnyOf: [0, 1, 0]) == reached)
        precondition(copy.reachableVertices(fromAnyOf: [0, 1, 0], using: .bfs()) == reached)

        copy.remove(vertex: 1)
        precondition(copy.reachableVertices(from: 0) == [0])
        precondition(tree.path(to: 2)?.edges == route.edges)
        precondition(bound.path(to: 2)?.edges == route.edges)
    }

    let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 0), (3, 3)])
    check(graph)
    try graph.withTaskCancellation { check($0) }

    let shifts = InlineGraph(edges: [(0, 1), (2, 1)])
    guard let sides = shifts.bipartition() else { preconditionFailure("Missing bipartition") }
    try shifts.verify(bipartition: sides)
    try shifts.verify(bipartition: (left: AnyIterator(sides.left.makeIterator()), right: Set(sides.right)))
    try graph.verify(oddCycle: [0, 1, 2])

    // A caller can distinguish a bad cycle and propagate other verification failures.
    do {
        try graph.verify(oddCycle: [0])
        preconditionFailure("There is no loop at 0")
    } catch let error as VerificationError {
        switch error {
            case .invalidCycle: break
            default: throw error
        }
    }
    print("Verified \(#function)")
}
