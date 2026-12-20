import Graphs

#if !CORE
    // A reference without argument labels or a contextual type must still
    // select the factory that accepts an explicit weight or capacity.
    func factoryReferences() {
        typealias Network = WeightedGraph<Int, Int>
        typealias Weight = Nonnegative<Int>
        let graph = Network {
            (0, 2, 8)
            (0, 1, 2)
            (1, 2, 3)
        }
        let make = DijkstraSearch<Network, Weight>.dijkstra
        let unit = make(.nonnegative(.uniform(1)))
        let stored = make(.nonnegative(.value))
        precondition(graph.shortestDistance(from: 0, to: 2, using: unit) == 1)
        precondition(graph.shortestDistance(from: 0, to: 2, using: stored) == 5)

        // A custom heuristic score keeps the additive A* overload out of consideration.
        typealias AStar = AStarSearch<Network, Weight, Float, Double>
        _ = AStar.aStar
        _ = SearchTraversal<AStar>.aStar
        _ = UniformCostSearchAlgorithm<Network, Weight>.uniformCostSearch
        _ = BellmanFordShortestPath<Network, Int>.bellmanFord
        _ = SPFAShortestPath<Network, Int>.spfa
        _ = BidirectionalDijkstraShortestPath<Network, Weight>.bidirectionalDijkstra
        _ = IDAStar<Network, Weight>.idaStar
        _ = DAGPaths<Network, Int>.dag
        _ = BottleneckPath<Network, Int>.widest
        _ = BottleneckPath<Network, Int>.minimax
        _ = Yen<Network, Weight>.yen
        _ = FloydWarshallAllPairs<Network, Int>.floydWarshall
        _ = Johnson<Network, Int>.johnson

        typealias Ties = BacktrackingDijkstraAllShortestPathsAlgorithm<Network, Weight>
        _ = Ties.backtrackingDijkstra
        _ = Ties.dijkstra
        _ = Ties.uniformCostSearch
        _ = SearchTraversal<DijkstraSearch<Network, Weight>>.dijkstra
        _ = SearchTraversal<UniformCostSearchAlgorithm<Network, Weight>>.uniformCostSearch
        _ = RepeatedSingleSource<DijkstraSearch<Network, Weight>>.dijkstra
        _ = RepeatedSingleSource<UniformCostSearchAlgorithm<Network, Weight>>.uniformCostSearch
        _ = RepeatedSingleSource<BellmanFordShortestPath<Network, Int>>.bellmanFord
        _ = RepeatedSingleSource<SPFAShortestPath<Network, Int>>.spfa

        // These references can still compile after changing arity. Bind first,
        // then call each function so inference cannot use the argument list.
        typealias Buckets = DialShortestDistances<Network>
        typealias All = RepeatedSingleSource<Buckets>
        typealias Predecessors = AllPredecessors<Network, Buckets.Event>
        let dial = Buckets.dial
        let allDial = All.dial
        let tiedDial = Predecessors.dial
        let binary = Buckets.zeroOneBFS
        let allBinary = All.zeroOneBFS
        let tiedBinary = Predecessors.zeroOneBFS
        let buckets = graph.shortestPathsForAllPairs(using: allDial(8, .value).allPairs())
        let hops = graph.shortestPathsForAllPairs(using: allBinary(.uniform(1)).allPairs())
        precondition(buckets.distance(from: 0, to: 2) == .finite(5))
        precondition(hops.distance(from: 0, to: 2) == .finite(1))
        for factory in [dial, tiedDial] {
            _ = factory(8, .value)
        }
        for factory in [binary, tiedBinary] {
            _ = factory(.uniform(1))
        }

        #if FULL
            let anytime = AnytimeAStar<Network, Weight>.anytimeAStar
            let repairing = AnytimeRepairingAStar<Network, Weight>.araStar
            let dStar = DStarLite<Network, Weight>.dStarLite
            let lifelong = LifelongPlanningAStar<Network, Weight>.lpaStar
            _ = anytime(.nonnegative(.value), .uniform(0), 3)
            _ = repairing(.nonnegative(.value), .uniform(0), 3)
            _ = dStar(.nonnegative(.value), nil)
            _ = lifelong(.nonnegative(.value), nil)
            _ = Prim<Network, Int>.prim
            _ = Prim<Network, Int>.Component.prim
            _ = Kruskal<Network, Int>.kruskal
            _ = Boruvka<Network, Int>.boruvka
            _ = Dinic<Network, Int>.dinic
            _ = EdmondsKarp<Network, Int>.edmondsKarp
            _ = FordFulkerson<Network, Int>.fordFulkerson
            _ = StoerWagner<Network, Int>.stoerWagner
        #endif
        print("Verified \(#function)")
    }
#endif
