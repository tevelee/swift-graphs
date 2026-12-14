#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing
    @Test func informedPlannerRekeysPendingWorkAfterMoving() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
            (5, 2, 3)
            (5, 1, 4)
        }
        var repaired = [Int]()
        let plan = graph.planner(
            from: 0,
            to: 2,
            using: .dStarLite(weight: .value, heuristic: { UInt(abs($0 - $1)) }).observing(.vertexExamined) { repaired.append($0) }
        )
        #expect(plan.distance() == 2)
        #expect(!repaired.contains(5))
        plan.moveStart(to: 5)
        #expect(plan.distance() == 3)
        let link = try #require(graph.outgoingEdges(of: 5).first { graph.destination(of: $0) == 2 })
        plan.setCost(nil, for: link)
        #expect(plan.path()?.vertices == [5, 1, 2])
        plan.restoreCost(for: link)
        #expect(plan.distance() == 3)
    }
#endif
