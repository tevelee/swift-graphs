import Graphs

func savedTies() {
    typealias Network = WeightedGraph<Int, UInt>
    typealias Edge = Network.EdgeDescriptor
    let graph = Network(vertices: [4]) {
        (0, 1, 1)
        (0, 1, 1)
        (0, 2, 1)
        (1, 2, 0)
        (2, 1, 0)
        (1, 3, 1)
        (2, 3, 1)
    }

    func check<Strategy: SingleSourceAllShortestPathsAlgorithm>(
        _ strategy: Strategy,
        distance: Strategy.Weight,
        routes: Int
    ) where Strategy.Graph == Network {
        var events = 0
        let saved = graph.shortestPaths(from: 0, using: strategy.observing { _ in events += 1 })
        let afterSearch = events
        precondition(saved.isComplete && afterSearch > 0)
        precondition(saved.distance(to: 3) == .finite(distance))
        precondition(saved.distance(to: 4) == .infinite)
        precondition(saved.distance(to: 5) == nil)

        // Start a second reader while the first still has routes to enumerate.
        #if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
            let paths: AnySequence<GraphPath<Int, Edge>> = saved.paths(to: 3, in: graph)
        #else
            let paths: AnySequence<GraphPath<Int, Edge>> = saved.paths(to: 3)
        #endif
        let first = paths.makeIterator()
        guard let route = first.next() else { preconditionFailure("Missing route") }
        let replay = Array(paths)
        let original = [route] + Array(first)
        precondition(original.count == routes && replay.count == routes)
        precondition(Set(original.map(\.edges)).count == routes)
        precondition(Set(original.map(\.edges)) == Set(replay.map(\.edges)))
        precondition(original.allSatisfy { Set($0.vertices).count == $0.vertices.count })
        precondition(events == afterSearch)
    }

    // Infer the row before using it. A result annotation at the call site can
    // mask a change in which overload Swift selects.
    let hops = graph.shortestPaths(from: 0, using: .bfs())
    let hopTies = graph.shortestPaths(from: 0, using: .bfs().recordingAllPredecessors())
    let _: SingleSourceShortestPaths<Int, Edge, Int> = hops.unbound
    let _: ShortestPathsWithAllPredecessors<Int, Edge, Int> = hopTies.unbound
    precondition(hops.distance(to: 3) == .finite(2))
    precondition(hopTies.predecessors[1]?.count == 2)
    #if !CORE
        let priced = graph.shortestPaths(from: 0, using: .dijkstra())
        let alternatives = graph.shortestPaths(from: 0, using: .dijkstra().recordingAllPredecessors())
        let _: SingleSourceShortestPaths<Int, Edge, UInt> = priced.unbound
        let _: ShortestPathsWithAllPredecessors<Int, Edge, UInt> = alternatives.unbound
        precondition(priced.distance(to: 3) == .finite(2))
        precondition(alternatives.predecessors[1]?.count == 3)
    #endif

    // BFS ignores the two cross edges. At zero cost each adds a simple alternative.
    check(BreadthFirstSearch<Network>().recordingAllPredecessors(), distance: 2, routes: 3)
    #if !CORE
        check(Dijkstra<Network, UInt>(weight: .value).recordingAllPredecessors(), distance: 2, routes: 6)
    #endif
    print("Verified \(#function)")
}
