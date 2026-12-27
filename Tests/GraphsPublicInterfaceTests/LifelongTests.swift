#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    @Test func storedLPAStarStrategiesCreateIndependentPlanners() throws {
        typealias Network = WeightedGraph<Int, UInt>
        let graph = Network {
            (0, 1, 1)
            (1, 2, 1)
            (0, 2, 5)
            (2, 3, 1)
        }
        let strategy = LPAStar<Network, UInt>(weight: .value)
        let first = graph.planner(from: 0, to: 2, using: strategy)
        let second = graph.planner(from: 0, to: 2, using: strategy)
        let link = try #require(graph.outgoingEdges(of: 1).first)
        first.setCost(nil, for: link)
        first.moveGoal(to: 3)
        #expect(first.distance() == 6)
        #expect(second.path()?.vertices == [0, 1, 2])
        first.restoreCost(for: link)
        #expect(first.distance() == 3)
    }

    @Test func lpaStarEstimatesFromTheVertexToTheCurrentGoal() {
        typealias Network = WeightedGraph<Int, UInt>
        let graph = Network(edges: [(0, 1, 1), (1, 2, 1), (2, 3, 1)])
        var goals: [Int] = []
        let strategy = LPAStar<Network, UInt>(weight: .value) { vertex, goal in
            goals.append(goal)
            return UInt(max(0, goal - vertex))
        }
        let plan = graph.planner(from: 0, to: 1, using: strategy)
        #expect(plan.distance() == 1)
        #expect(Set(goals) == [1])
        goals.removeAll()
        plan.moveGoal(to: 3)
        #expect(plan.path()?.vertices == [0, 1, 2, 3])
        #expect(Set(goals) == [3])
    }

    @Test func lifelongPlanningRepairsPrefixesInOriginalDirection() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
            (0, 2, 6)
            (2, 3, 1)
            (3, 0, 9)
        }
        var visited: [Int] = []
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
