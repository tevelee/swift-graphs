#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing
    @Test func lifelongPlanningRepairsPrefixesInOriginalDirection() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
            (0, 2, 6)
            (2, 3, 1)
            (3, 0, 9)
        }
        var visited = [Int]()
        let plan = graph.planner(
            from: 0,
            to: 2,
            using: .lpaStar(weight: .value, heuristic: { UInt(abs($0 - $1)) }).observing(.vertexExamined) { visited.append($0) }
        )
        let link = try #require(graph.outgoingEdges(of: 1).first { graph.destination(of: $0) == 2 })
        #expect(plan.path()?.edges.last == link)
        let count = visited.count
        #expect(plan.distance() == 2)
        #expect(visited.count == count)
        plan.setCost(nil, for: link)
        #expect(plan.path()?.vertices == [0, 2])
        plan.moveGoal(to: 3)
        #expect(plan.distance() == 7)
        plan.restoreCost(for: link)
        #expect(plan.path()?.vertices == [0, 1, 2, 3])
        plan.moveGoal(to: 0)
        #expect(plan.distance() == 0)
    }
#endif
