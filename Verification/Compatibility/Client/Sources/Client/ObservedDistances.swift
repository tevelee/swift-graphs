import Graphs

// A downstream wrapper can opt into just the point query when its base supports it.
private struct PointQuery<Base: AlgorithmObserving>: AlgorithmObserving {
    typealias Event = Base.Event
    let base: Base
}

extension PointQuery: ShortestDistanceAlgorithm where Base: ShortestDistanceAlgorithm {
    func shortestDistance(
        from source: Base.Graph.VertexDescriptor,
        until isGoal: (Base.Graph.VertexDescriptor) -> Bool,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Base.Distance? {
        base.shortestDistance(from: source, until: isGoal, in: graph, observation: observation)
    }
}

private typealias Network = WeightedGraph<Int, UInt>

func observedDistances() {
    let graph = Network {
        (0, 1, 2)
        (1, 2, 3)
        (0, 2, 9)
    }

    var events = 0
    let bfs = BreadthFirstSearch<Network>()
    let query = PointQuery(base: bfs).observing { _ in events += 1 }
    let hops: BreadthFirstSearch<Network>.Distance? = graph.shortestDistance(from: 0, to: 2, using: query)
    precondition(hops == 1 && events > 0)

    typealias HopsMap = DictionaryPropertyMap<Int, Int?>
    typealias BFS = BreadthFirstSearch<Network>
    typealias Fill = (Int, Network, HopsMap, AlgorithmObservation<BFS.Event>?) -> HopsMap
    let fill: Fill = bfs.shortestDistances
    let unbound: (BFS) -> Fill = BFS.shortestDistances
    let empty = HopsMap(defaultValue: nil)
    func distances<A: ShortestDistancesAlgorithm<Network, Int>>(_ strategy: A, seed: borrowing HopsMap) -> HopsMap {
        strategy.shortestDistances(from: 0, in: graph, storingIn: copy seed)
    }
    precondition(fill(0, graph, empty, nil)[2] == 1)
    precondition(unbound(bfs)(1, graph, empty, nil)[2] == 1)
    let observed = bfs.observing { _ in events += 1 }
    precondition(distances(observed, seed: empty)[2] == 1 && empty[2] == nil)
    let contextual = bfs.allowingTraversal { _ in true }
    precondition(contextual.shortestDistances(from: 0, in: graph, storingIn: empty, observation: nil)[2] == 1)
    precondition(bfs.distancesOnly().shortestDistances(from: 0, in: graph, storingIn: empty, observation: nil)[2] == 1)

    func costs<A: ShortestDistancesAlgorithm>(using strategy: ObservedAlgorithm<A>) -> [Int: A.Distance]
    where A.Graph == Network {
        graph.shortestDistances(from: 0, using: strategy)
    }

    // The same observed strategy supplies both row forms. A sink has only
    // its own sparse distance, but its saved row also records unreachable vertices.
    func checkRows<A: ShortestDistancesAlgorithm & SingleSourceShortestPathAlgorithm>(
        using strategy: ObservedAlgorithm<A>,
        expected: [Int: A.Distance]
    ) where A.Graph == Network, A.Distance == A.Weight {
        #if RELEASED_0_12_0 || RELEASED_0_13_0 || RELEASED_0_14_0
            let sparse = Array(graph.distanceRows(using: strategy))
            let saved = Array(graph.shortestPathRows(using: strategy))
        #else
            let sparse = Array(graph.lazy.shortestDistancesForAllPairs(repeating: strategy))
            let saved = Array(graph.lazy.shortestPathsForAllPairs(repeating: strategy))
        #endif
        let table = graph.shortestPathsForAllPairs(repeating: strategy)
        precondition(table.distances[0] == saved[0].distances)
        precondition(table.distances[2] == saved[2].distances)
        precondition(sparse.map(\.source) == [0, 1, 2])
        precondition(saved.compactMap(\.source) == [0, 1, 2])
        precondition(sparse[0].distances == expected)
        precondition(saved[0].distances == expected.mapValues { .finite($0) })
        precondition(sparse[2].distances == [2: .zero])
        precondition(saved[2].distances == [0: .infinite, 1: .infinite, 2: .finite(.zero)])
    }

    #if CORE
        let row: [Int: BreadthFirstSearch<Network>.Distance] = costs(using: bfs.observing { _ in })
        precondition(row == [0: 0, 1: 1, 2: 1])
        checkRows(using: bfs.observing { _ in }, expected: row)
    #else
        let dijkstra = Dijkstra<Network, UInt>(weight: .value)
        let seed = DictionaryPropertyMap<Int, UInt?>(defaultValue: nil)
        let weightedRow = dijkstra.shortestDistances(from: 0, in: graph, storingIn: seed, observation: nil)
        let uniform = UniformCostSearch<Network, UInt>(weight: .value)
        precondition(weightedRow[2] == 5 && uniform.shortestDistances(from: 0, in: graph, storingIn: seed, observation: nil)[2] == 5)
        let dial = Dial<Network>.dial(maximumEdgeWeight: 9, weight: .value { Int($0) })
        precondition(dial.shortestDistances(from: 0, in: graph, storingIn: empty, observation: nil)[2] == 5)
        func checkDAG<G: TopologicallyOrderedGraph>(_ dag: G) where G.VertexDescriptor == Int, G.EdgeDescriptor == Network.EdgeDescriptor {
            let strategy = DAGPaths<G, UInt>(weight: .edge { graph[$0] })
            precondition(strategy.shortestDistances(from: 0, in: dag, storingIn: seed, observation: nil)[2] == 5)
        }
        guard let dag = graph.acyclicView() else { preconditionFailure("Expected an acyclic network") }
        checkDAG(dag)
        let row = costs(using: dijkstra.observing { _ in })
        precondition(row == [0: 0, 1: 2, 2: 5])
        checkRows(using: dijkstra.observing { _ in }, expected: row)

        #if FULL
            func best<A: AnytimePathAlgorithm>(using strategy: ObservedAlgorithm<A>) -> A.Distance?
            where A.Graph == Network {
                graph.pathSolutions(from: 0, to: 2, using: strategy).map(\.cost).last
            }

            let search: AnytimeAStar<Network, UInt> = .anytimeAStar(weight: .value, heuristic: .uniform(0))
            precondition(best(using: search.observing { _ in }) == row[2])
        #else
            // Default clients can also name the concrete wrapper's distance directly.
            typealias Hops = ObservedAlgorithm<BreadthFirstSearch<Network>>
            typealias Weighted = ObservedAlgorithm<Dijkstra<Network, UInt>>
            let direct: Hops.Distance? =
                graph.shortestDistance(from: 0, to: 2, using: bfs.observing { _ in })
            let weighted: [Int: Weighted.Distance] = row
            precondition(direct == hops && weighted[2] == 5)
        #endif
    #endif
    print("Verified \(#function)")
}
