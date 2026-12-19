import Graphs

func observedRoutes() {
    typealias Network = WeightedGraph<Int, Int>
    let graph = Network {
        (0, 1, 4)
        (1, 2, -1)
        (3, 2, 1)
    }
    // Clients can name the concrete traversal or use the strategy's associated type.
    let visits: MultiSourceVisits<BreadthFirstSearch<Network>, Int> = BFSSearch<Network>().search(
        fromAnyOf: [0, 3], in: graph, observation: nil
    )
    let inferred: MultiSourceVisits<BFSSearch<Network>.SearchSequence, Int> = visits
    precondition(inferred.settledPaths().path(to: 2)?.vertices == [3, 2])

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
            precondition(table.path(from: 0, to: 2, in: graph)?.vertices == [0, 1, 2])
        }
        checkTable(
            using: .johnson(weight: .value).observing { event in
                if case .dijkstraStarted(let source) = event { starts.append(source) }
            }
        )
        precondition(starts.sorted() == [0, 1, 2, 3])
    #endif
    print("Verified \(#function)")
}
