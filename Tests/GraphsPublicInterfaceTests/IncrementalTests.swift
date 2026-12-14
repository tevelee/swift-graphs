#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    @Test func plannerRepairsDirectedChangesAndReusesWork() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 0)
            (2, 1, 0)
            (2, 3, 1)
            (0, 3, 7)
            (3, 0, 9)
        }
        var visited = [Int]()
        let strategy = DStarLite<WeightedGraph<Int, UInt>, UInt>(weight: .value)
        let plan = graph.planner(from: 0, to: 3, using: strategy.observing { visited.append($0) })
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
#endif
