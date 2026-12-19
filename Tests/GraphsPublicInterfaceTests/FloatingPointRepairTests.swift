#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    @Test func floatingPointClosureInvalidatesRoundedCycle() throws {
        let large = 9_007_199_254_740_992.0
        let graph = WeightedGraph<Int, Double> {
            (0, 1, 1)
            (1, 2, 1)
            (2, 1, 1)
            (2, 3, large)
            (0, 3, large + 2)
        }
        let coordinate = [0.0, 1, 2, 0]
        let plan = graph.planner(from: 0, to: 3, using: .dStarLite(weight: .nonnegative(.value), heuristic: { abs(coordinate[$0] - coordinate[$1]) }))
        _ = plan.distance()
        let bridge = try #require(graph.outgoingEdges(of: 2).first { $0.destination == 3 })
        plan.setCost(nil, for: bridge)
        try #require(plan.distance() == large + 2)
        #expect(plan.path()?.vertices == [0, 3])
        plan.restoreCost(for: bridge)
        #expect(plan.distance() == large + 2)
    }

    @Test func exhaustedForwardRepairsStayCachedUntilTheStartOrCostsChange() throws {
        let large = 9_007_199_254_740_992.0
        let graph = WeightedGraph<Int, Double> {
            (0, 1, 1)
            (1, 2, large)
            (0, 3, 1)
        }
        let bridge = try #require(graph.outgoingEdges(of: 1).first)
        var visits: [Int] = []
        let plan = graph.planner(
            from: 0,
            to: 2,
            using: .dStarLite(weight: .nonnegative(.value)).observing(.vertexExamined) { visits.append($0) }
        )
        // Adding one to the large suffix forces travel-order accumulation.
        #expect(plan.distance() == large)
        plan.setCost(nil, for: bridge)
        visits.removeAll()
        #expect(plan.distance() == nil)
        #expect(!visits.isEmpty)
        visits.removeAll()
        #expect(plan.path() == nil)
        #expect(plan.distance() == nil)
        #expect(visits.isEmpty)

        plan.moveStart(to: 2)
        #expect(plan.distance() == 0)
        plan.moveStart(to: 0)
        #expect(plan.path() == nil)
        plan.restoreCost(for: bridge)
        #expect(plan.path()?.vertices == [0, 1, 2])
        #expect(plan.distance() == large)
    }

    @Test func floatingPointLPAAccumulatesFromSource() throws {
        let large = 9_007_199_254_740_992.0
        let graph = WeightedGraph<Int, Double> {
            (0, 1, 1)
            (1, 2, 1)
            (2, 3, 1)
            (3, 4, large)
            (0, 4, large + 2)
        }
        let direct = try #require(graph.outgoingEdges(of: 0).first { $0.destination == 4 })
        let plan = graph.planner(from: 0, to: 4, using: .lpaStar(weight: .nonnegative(.value)))
        #expect(plan.distance() == large + 2)
        #expect(plan.path()?.edges == [direct])
        plan.setCost(nil, for: direct)
        #expect(plan.distance() == large + 4)
        plan.moveGoal(to: 3)
        #expect(plan.distance() == 3)
        plan.restoreCost(for: direct)
        plan.moveGoal(to: 4)
        #expect(plan.path()?.edges == [direct])
    }
#endif
