import Graphs

func observedRoutes() {
    typealias Network = WeightedGraph<Int, Int>
    let graph = Network {
        (0, 1, 4)
        (1, 2, -1)
        (3, 2, 1)
    }
    precondition(graph.shortestPath(from: 0, to: 2)?.vertices == [0, 1, 2])
    precondition(graph.shortestPath(fromAnyOf: [0, 3], to: 2)?.vertices == [3, 2])
    let hops = graph.shortestPathsForAllPairs(using: .bfs().allPairs())
    precondition(hops.distance(from: 0, to: 2) == .finite(2))
    #if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
        precondition(hops.path(from: 0, to: 2, in: graph)?.vertices == [0, 1, 2])
        precondition(graph.distanceRows(using: .bfs()).map(\.source).count == 4)
        precondition(graph.shortestPathRows(using: .bfs()).map(\.isComplete).count == 4)
    #else
        precondition(hops.path(from: 0, to: 2)?.vertices == [0, 1, 2])
        precondition(hops.shortestPaths(from: 0)?.tree()?.depth(of: 2) == 2)
        let _: AllPairsShortestPaths<Int, Network.EdgeDescriptor, Int> = hops.unbound
        precondition(Array(graph.lazy.shortestDistancesForAllPairs(repeating: .bfs())).count == 4)
        precondition(Array(graph.lazy.shortestPathsForAllPairs(repeating: .bfs())).count == 4)
    #endif
    // Clients can name the concrete traversal or use the strategy's associated type.
    let visits: MultiSourceVisits<BreadthFirstSearchVisits<Network>, Int> = BreadthFirstSearch<Network>().search(
        fromAnyOf: [0, 3],
        in: graph,
        observation: nil
    )
    let inferred: MultiSourceVisits<BreadthFirstSearch<Network>.SearchSequence, Int> = visits
    precondition(inferred.settledPaths().path(to: 2)?.vertices == [3, 2])

    func checkBoth<A: MultiSourceSearchAlgorithm & SearchAlgorithm & ShortestDistancesAlgorithm>(_ strategy: A)
    where A.Graph == Network, A.Distance == Int {
        let single = graph.search(from: 0, using: strategy)
        precondition(single.map(\.currentVertex) == [0, 1, 2])
        precondition(graph.shortestDistances(from: 0, using: strategy)[2] == 2)
        precondition(graph.shortestDistances(fromAnyOf: [0, 3], using: strategy)[2] == 1)
    }
    checkBoth(.bfs())

    var discoveries: [Int] = []
    func checkNearestRoots(using strategy: some MultiSourceSearchAlgorithm<Network, Int>) {
        let visits = graph.search(fromAnyOf: [0, 3], using: strategy)
        precondition(discoveries.isEmpty)
        let routes = visits.settledPaths()
        precondition(routes.path(to: 1)?.vertices == [0, 1])
        precondition(routes.path(to: 2)?.vertices == [3, 2])
        precondition(discoveries == [0, 3, 1, 2])
    }
    checkNearestRoots(using: .bfs().observing(.vertexDiscovered) { discoveries.append($0) })

    #if !CORE
        var starts: [Int] = []
        func checkTable(using strategy: some ShortestPathsForAllPairsAlgorithm<Network, Int>) {
            let table = graph.shortestPathsForAllPairs(using: strategy)
            precondition(table.distance(from: 0, to: 2) == .finite(3))
            precondition(table.distance(from: 2, to: 0) == .infinite)
            #if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
                precondition(table.path(from: 0, to: 2, in: graph)?.vertices == [0, 1, 2])
            #else
                precondition(table.path(from: 0, to: 2)?.vertices == [0, 1, 2])
            #endif
        }
        checkTable(
            using: .johnson(weight: .value).observing { event in
                if case .dijkstraStarted(let source) = event { starts.append(source) }
            }
        )
        precondition(starts.sorted() == [0, 1, 2, 3])
    #endif
    checkSettledRoutes()
    print("Verified \(#function)")
}

private func checkSettledRoutes() {
    typealias Network = WeightedGraph<Int, Int>
    let graph = Network {
        (0, 1, 1)
        (3, 2, 0)
        (2, 1, 0)
        (1, 4, 1)
    }
    var examined: [Int] = []
    func check<A: MultiSourceSearchAlgorithm>(_ strategy: A, cost: Int, route: [Int])
    where A.Graph == Network, A.Distance == Int {
        examined.removeAll()
        let visits = graph.search(fromAnyOf: [0, 3, 0], using: strategy)
        let routes: SettledPaths<MultiSourceVisits<A.SearchSequence, Int>> = visits.settledPaths()
        let paths = routes.paths()
        precondition(examined.isEmpty)
        precondition(routes.distance(to: 1) == cost)
        precondition(routes.hasReached(1) && !routes.hasReached(4))
        let prefix = examined
        precondition(routes.origin(of: 1) == route.first)
        guard let edge = routes.predecessorEdge(of: 1) else { preconditionFailure("Missing predecessor") }
        precondition(graph.source(of: edge) == route.dropLast(2).last)
        precondition(examined == prefix)
        precondition(paths[4]?.vertices == route)
        precondition(routes[4] == cost + 1)
        precondition(examined.last == 4 && Set(examined).count == examined.count)
    }

    check(.bfs().observing(.vertexExamined) { examined.append($0) }, cost: 1, route: [0, 1, 4])
    #if !CORE
        let cheapest = [3, 2, 1, 4]
        check(.dijkstra(weight: .nonnegative(.value)).observing(.vertexExamined) { examined.append($0) }, cost: 0, route: cheapest)
        check(.uniformCostSearch(weight: .nonnegative(.value)).observing(.vertexExamined) { examined.append($0) }, cost: 0, route: cheapest)
        check(.dial(maximumEdgeWeight: 1, weight: .value).observing(.vertexExamined) { examined.append($0) }, cost: 0, route: cheapest)
        check(.zeroOneBFS(weight: .value).observing(.vertexExamined) { examined.append($0) }, cost: 0, route: cheapest)
    #endif
}
