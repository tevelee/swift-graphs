#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    @Test func plannersShareSinglePassRowsButKeepTheirOwnChanges() {
        let local = SimpleEdge(source: 0, destination: 1)
        let express = SimpleEdge(source: 0, destination: 2)
        let connection = SimpleEdge(source: 1, destination: 2)
        var rows = [0: [local, express], 1: [connection], 2: []]
        var reads: [Int] = []
        let service = LazyIncidenceGraph(edges: { (stop: Int) in
            reads.append(stop)
            return rows.removeValue(forKey: stop) ?? []
        }).withVertices(0 ... 2)
        let trains = service.memoized().indexingIncomingEdges()
        let rider = trains.planner(from: 0, to: 2, using: .dStarLite(weight: .unit))
        let dispatcher = trains.planner(from: 0, to: 2, using: .lpaStar(weight: .unit))
        #expect(rider.path()?.edges == [express])
        #expect(dispatcher.path()?.edges == [express])

        rider.setCost(nil, for: express)
        #expect(rider.path()?.edges == [local, connection])
        #expect(dispatcher.path()?.edges == [express])

        rider.moveStart(to: 1)
        dispatcher.moveGoal(to: 1)
        #expect(rider.path()?.edges == [connection])
        #expect(dispatcher.path()?.edges == [local])
        #expect(reads == [0, 1, 2])
    }

    @Test func plannerRepairsDirectedChangesAndReusesWork() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 0)
            (2, 1, 0)
            (2, 3, 1)
            (0, 3, 7)
            (3, 0, 9)
        }
        var visited: [Int] = []
        let strategy = DStarLite<WeightedGraph<Int, UInt>, UInt>(weight: .value)
        let plan = graph.planner(from: 0, to: 3, using: strategy.observing(.vertexExamined) { visited.append($0) })
        let link = try #require(graph.outgoingEdges(of: 2).first { graph.destination(of: $0) == 3 })
        #expect(plan.path()?.vertices == [0, 1, 2, 3])
        let count = visited.count
        #expect(plan.distance() == 2)
        plan.moveStart(to: 1)
        #expect(plan.distance() == 1)
        #expect(visited.count == count)
        plan.setCost(nil, for: link)
        #expect(plan.path() == nil)
        plan.moveStart(to: 0)
        #expect(plan.path()?.vertices == [0, 3])
        plan.setCost(2, for: link)
        #expect(plan.distance() == 3)
        plan.setCost(20, for: link)
        #expect(plan.distance() == 7)
        plan.restoreCost(for: link)
        #expect(plan.distance() == 2)
        plan.moveStart(to: 3)
        #expect(plan.path()?.vertices == [3])
    }

    @Test(arguments: [false, true])
    func aLaterEqualCostRouteCanStillImproveTheHopCount(forward: Bool) {
        // The three-hop route is offered first. The remaining zero-cost
        // edge on the other route can still win the tie.
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, forward ? 0 : 2)
            (1, 2, 0)
            (2, 4, forward ? 2 : 0)
            (0, 3, forward ? 2 : 0)
            (3, 4, forward ? 0 : 2)
        }
        if forward {
            let plan = graph.planner(from: 0, to: 4, using: .lpaStar(weight: .value))
            #expect(plan.path()?.vertices == [0, 3, 4])
        } else {
            let plan = graph.planner(from: 0, to: 4, using: .dStarLite(weight: .value))
            #expect(plan.path()?.vertices == [0, 3, 4])
        }
    }

    @Test func repairsAgreeWithFreshSearches() {
        let graph = WeightedGraph<Int, UInt>(vertices: Array(0 ..< 7)) {
            for u in 0 ..< 7 { for v in 0 ..< 7 where (u + v) % 3 != 0 { (u, v, UInt((u * 7 + v) % 5)) } }
        }
        let planner = graph.planner(from: 0, to: 6, using: .dStarLite(weight: .value))
        let edges = Array(graph.edges())
        var weights = Dictionary(uniqueKeysWithValues: edges.map { ($0, graph[$0]) })
        var seed: UInt64 = 72
        for step in 0 ..< 240 {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1
            let edge = edges[Int(seed % UInt64(edges.count))]
            let cost: UInt? = step % 4 == 0 ? nil : UInt((seed >> 12) % 8)
            weights[edge] = cost
            planner.setCost(cost, for: edge)
            let start = Int((seed >> 8) % 7)
            planner.moveStart(to: start)
            let current = graph.filterEdges { weights[$0] != nil }
            let expected = current.shortestDistance(from: start, to: 6, using: .dijkstra(weight: .edge { weights[$0]! }))
            #expect(planner.distance() == expected, "step \(step)")
            #expect(planner.path()?.edges.reduce(UInt(0)) { $0 + weights[$1]! } == expected, "step \(step)")
        }
    }

    @Test func floatingPointRoutesUseTravelOrder() throws {
        let large = 9_007_199_254_740_992.0
        let graph = WeightedGraph<Int, Double> {
            (0, 1, 1)
            (1, 2, 1)
            (2, 3, 1)
            (3, 4, large)
            (0, 4, large + 2)
        }
        let direct = try #require(graph.outgoingEdges(of: 0).first { $0.destination == 4 })
        let plan = graph.planner(from: 0, to: 4, using: .dStarLite(weight: .nonnegative(.value)))
        #expect(plan.distance() == large + 2)
        #expect(plan.path()?.edges == [direct])
        plan.setCost(nil, for: direct)
        #expect(plan.distance() == large + 4)
        plan.setCost(Nonnegative(0.5), for: direct)
        #expect(plan.distance() == 0.5)
        plan.restoreCost(for: direct)
        #expect(plan.distance() == large + 2)
        plan.moveStart(to: 1)
        #expect(plan.path()?.vertices == [1, 2, 3, 4])
        #expect(plan.distance() == large + 2)
    }

    @Test func exactBinaryCostsReuseSuffixesUntilPrecisionIsLost() throws {
        let graph = WeightedGraph<Int, Float> {
            for vertex in 0 ..< 20 { (vertex, vertex + 1, 0.5) }
        }
        let first = try #require(graph.outgoingEdges(of: 0).first)
        var visits: [Int] = []
        let plan = graph.planner(from: 0, to: 20, using: .dStarLite(weight: .nonnegative(.value)).observing(.vertexExamined) { visits.append($0) })
        #expect(plan.distance() == 10)
        visits.removeAll()
        plan.setCost(Nonnegative(1), for: first)
        #expect(plan.distance() == 10.5)
        #expect(!visits.contains(10))
        plan.setCost(Nonnegative(16_777_216), for: first)
        #expect(plan.distance() == 16_777_216)
        plan.restoreCost(for: first)
        #expect(plan.distance() == 10)
    }

    @Test func fractionalRepairsMatchFreshForwardSearches() {
        typealias Network = WeightedGraph<Int, Double>
        let values = [0.0, 0.25, 0.5, 1, 2, 0.1, 9_007_199_254_740_992]
        for seed in 0 ..< 96 {
            var random = UInt64(seed)
            func index(_ count: Int) -> Int {
                random = random &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return Int((random >> 32) % UInt64(count))
            }
            let graph = Network(vertices: Array(0 ..< 6)) {
                for _ in 0 ..< 16 { (index(6), index(6), values[index(values.count)]) }
            }
            let planner = graph.planner(from: 0, to: 5, using: .dStarLite(weight: .nonnegative(.value)))
            let edges = Array(graph.edges())
            for _ in 0 ..< 6 {
                let edge = edges[index(edges.count)]
                let cost = values[index(values.count)]
                let start = index(6)
                planner.moveStart(to: start)
                planner.setCost(Nonnegative(cost), for: edge)
                let weight = CostDefinition<Network, Double>.edge { $0 == edge ? cost : graph[$0] }
                let expected = graph.shortestDistance(from: start, to: 5, using: .dijkstra(weight: .nonnegative(weight)))
                #expect(planner.distance() == expected, "seed \(seed)")
                let actual = planner.path()?.edges.reduce(0.0) { $0 + ($1 == edge ? cost : graph[$1]) }
                #expect(actual == expected, "seed \(seed)")
                planner.restoreCost(for: edge)
            }
        }
    }
#endif
