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
        // Some strategies changed names, so a factory call supplies their type.
        func route<S: ShortestPathAlgorithm>(_: S) -> S.Type where S.Graph == Network { S.self }
        func table<S: ShortestPathsForAllPairsAlgorithm>(_: S) -> S.Type where S.Graph == Network { S.self }
        func repeated<S: SingleSourceShortestPathAlgorithm>(_: S.Type) -> RepeatedSingleSource<S>.Type { RepeatedSingleSource<S>.self }
        func traversal<S: SearchAlgorithm>(_: S.Type) -> SearchTraversal<S>.Type { SearchTraversal<S>.self }
        func ties<S: AllShortestPathsAlgorithm>(_: S) -> S.Type where S.Graph == Network { S.self }

        let make = Dijkstra<Network, Weight>.dijkstra
        let unit = make(.nonnegative(.uniform(1)))
        let stored = make(.nonnegative(.value))
        precondition(graph.shortestDistance(from: 0, to: 2, using: unit) == 1)
        precondition(graph.shortestDistance(from: 0, to: 2, using: stored) == 5)
        let goal = stored.until
        let priced: WithGoal<Dijkstra<Network, Weight>, Network> = goal { $0 == 2 }
        precondition(graph.shortestDistance(from: 0, using: priced) == 5)
        let searched: Dijkstra<Network, Weight>.Graph = graph
        precondition(searched.vertexCount == 3)

        // A custom heuristic score keeps the additive A* overload out of consideration.
        typealias Estimated = AStar<Network, Weight, Float, Double>
        _ = Estimated.aStar
        _ = SearchTraversal<Estimated>.aStar
        _ = route(.uniformCostSearch(weight: .nonnegative(.value))).uniformCostSearch
        _ = route(.bellmanFord(weight: .value)).bellmanFord
        _ = route(.spfa(weight: .value)).spfa
        _ = route(.bidirectionalDijkstra(weight: .nonnegative(.value))).bidirectionalDijkstra
        _ = IDAStar<Network, Weight>.idaStar
        _ = DAGPaths<Network, Int>.dag
        _ = BottleneckPath<Network, Int>.widest
        _ = BottleneckPath<Network, Int>.minimax
        _ = Yen<Network, Weight>.yen
        _ = table(.floydWarshall(weight: .value)).floydWarshall
        _ = Johnson<Network, Int>.johnson

        let tied = ties(.backtrackingDijkstra(weight: .nonnegative(.value)))
        _ = tied.backtrackingDijkstra
        _ = tied.dijkstra
        _ = tied.uniformCostSearch
        _ = SearchTraversal<Dijkstra<Network, Weight>>.dijkstra
        _ = traversal(route(.uniformCostSearch(weight: .nonnegative(.value)))).uniformCostSearch
        _ = RepeatedSingleSource<Dijkstra<Network, Weight>>.dijkstra
        _ = repeated(route(.uniformCostSearch(weight: .nonnegative(.value)))).uniformCostSearch
        _ = repeated(route(.bellmanFord(weight: .value))).bellmanFord
        _ = repeated(route(.spfa(weight: .value))).spfa

        // These references can still compile after changing arity. Bind first,
        // then call each function so inference cannot use the argument list.
        typealias Buckets = Dial<Network>
        typealias All = RepeatedSingleSource<Buckets>
        typealias Predecessors = AllPredecessors<Network, Buckets.Event>
        let dial = Buckets.dial
        let attach = Buckets.until
        let bounded: WithGoal<Buckets, Network> = attach(dial(8, .value))({ $0 == 2 })
        precondition(graph.shortestPath(from: 0, using: bounded)?.vertices == [0, 1, 2])
        let allDial = All.dial
        let tiedDial = Predecessors.dial
        let binary = Buckets.zeroOneBFS
        let allBinary = All.zeroOneBFS
        let tiedBinary = Predecessors.zeroOneBFS
        let buckets = graph.shortestPathsForAllPairs(repeating: allDial(8, .value))
        let hops = graph.shortestPathsForAllPairs(repeating: allBinary(.uniform(1)))
        precondition(buckets.distance(from: 0, to: 2) == .finite(5))
        precondition(hops.distance(from: 0, to: 2) == .finite(1))
        for factory in [dial, tiedDial] {
            _ = factory(8, .value)
        }
        for factory in [binary, tiedBinary] {
            _ = factory(.uniform(1))
        }

        // A stored unsigned value also allows the shorthand. Bare references keep their original arity.
        typealias Compact = WeightedGraph<Int, UInt8>
        let compact = Compact { (0, 1, 1) }
        let makeEstimate = AStar<Compact, UInt8, Float, Double>.aStar
        let estimate = makeEstimate(.value, .uniform(0)) { Double($0) + Double($1) }
        precondition(compact.shortestDistance(from: 0, to: 1, using: estimate) == 1)
        let compactDial = Dial<Compact>.dial
        let compactBinary = Dial<Compact>.zeroOneBFS
        let cost: CostDefinition<Compact, Int> = .value { Int($0) }
        precondition(compact.shortestDistance(from: 0, to: 1, using: compactDial(1, cost)) == 1)
        precondition(compact.shortestDistance(from: 0, to: 1, using: compactBinary(cost)) == 1)

        #if FULL
            let anytime = AnytimeAStar<Network, Weight>.anytimeAStar
            let repairing = ARAStar<Network, Weight>.araStar
            let dStar = DStarLite<Network, Weight>.dStarLite
            let lifelong = LPAStar<Network, Weight>.lpaStar
            _ = anytime(.nonnegative(.value), .uniform(0), 3)
            _ = repairing(.nonnegative(.value), .uniform(0), 3)
            _ = dStar(.nonnegative(.value), nil)
            _ = lifelong(.nonnegative(.value), nil)
            let makePrim = Prim<Network, Int>.prim
            typealias Component = Prim<Network, Int>.Component
            #if RELEASED_0_14_0
                let select = Component.prim
                let from: (Int) -> Component = Component.prim
            #else
                let select: (CostDefinition<Network, Int>, Int) -> Component = { makePrim($0).startingAt($1) }
                let from = makePrim(.value).startingAt
            #endif
            precondition(graph.minimumSpanningTree(using: select(.value, 1))?.totalWeight == 5)
            precondition(graph.minimumSpanningTree(using: from(2))?.totalWeight == 5)
            precondition(graph.minimumSpanningTree(using: from(3)) == nil)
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
