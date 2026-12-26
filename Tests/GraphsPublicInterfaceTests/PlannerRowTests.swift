#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    extension ArrayRowTests {
        @Test(arguments: [false, true])
        func closingOneOfTwoTiedEdgesChangesThePath(forward: Bool) throws {
            let input = Input(edges: [(0, 1), (0, 1), (0, 1), (0, 0), (1, 1)])
            let weight = CostDefinition<Input, UInt>.edge { [1, 1, 5, 0, 0][$0] }
            let distance: () -> UInt?
            let path: () -> GraphPath<Int, Int>?
            let close: (Int) -> Void
            let restore: (Int) -> Void
            if forward {
                let plan = input.planner(from: 0, to: 1, using: .lpaStar(weight: weight))
                distance = plan.distance
                path = plan.path
                close = { plan.setCost(nil, for: $0) }
                restore = { plan.restoreCost(for: $0) }
            } else {
                let plan = input.planner(from: 0, to: 1, using: .dStarLite(weight: weight))
                distance = plan.distance
                path = plan.path
                close = { plan.setCost(nil, for: $0) }
                restore = { plan.restoreCost(for: $0) }
            }
            let first = try #require(path()?.edges.first)
            let other = first == 0 ? 1 : 0
            close(first)
            #expect(path()?.edges == [other])
            // The zero-cost loops cannot support the previous distance.
            close(other)
            #expect(distance() == 5)
            #expect(path()?.edges == [2])
            close(2)
            #expect(distance() == nil)
            #expect(path() == nil)
            restore(first)
            #expect(path()?.edges == [first])
            #expect(!input.reopened)
        }

        @Test func aClosureOnAReversedIncidenceKeepsTheOriginalDescriptors() {
            let input = Input()
            let graph = input.undirected()
            let cost = CostDefinition<UndirectedGraphView<Input>, UInt>.edge { [6, 2, 1][$0.base] }
            let plan = graph.planner(from: 0, to: 1, using: .dStarLite(weight: cost))
            #expect(input.outgoing.isEmpty)
            #expect(input.incoming.isEmpty)
            let first = UndirectedGraphView<Input>.EdgeDescriptor(base: 2, flipped: true)
            let second = UndirectedGraphView<Input>.EdgeDescriptor(base: 1, flipped: true)
            #expect(plan.path()?.edges == [first, second])
            plan.setCost(nil, for: first)
            #expect(plan.distance() == 6)
            plan.restoreCost(for: first)
            #expect(plan.path()?.edges == [first, second])
            #expect(!input.reopened)
        }

        @Test func cancellingTheFirstCostStopsTheRestOfABufferedRow() async {
            await Task {
                let input = Input(edges: [(0, 1), (0, 1), (0, 1)])
                var priced: [Int] = []
                let result = try? input.withTaskCancellation { graph in
                    let cost = CostDefinition<CancellableGraphView<Input>, UInt>.edge { edge in
                        priced.append(edge)
                        withUnsafeCurrentTask { $0?.cancel() }
                        return 1
                    }
                    return graph.planner(from: 0, to: 1, using: .dStarLite(weight: cost)).distance()
                }
                #expect(result == nil)
                #expect(priced == [0])
            }.value
        }

        @Test func reverseRepairsRetainBothDirections() {
            let input = Input()
            let cost = CostDefinition<Input, UInt>.edge { [6, 2, 1][$0] }
            let plan = input.planner(from: 1, to: 0, using: .dStarLite(weight: cost))
            #expect(plan.distance() == 3)
            #expect(plan.path()?.edges == [1, 2])
            plan.setCost(nil, for: 2)
            #expect(plan.path()?.edges == [0])
            plan.moveStart(to: 2)
            #expect(plan.distance() == nil)
            plan.restoreCost(for: 2)
            #expect(plan.distance() == 1)
            plan.moveStart(to: 1)
            #expect(plan.path()?.edges == [1, 2])
            #expect(!input.reopened)
        }

        @Test func forwardRepairsRetainBothDirections() {
            let input = Input()
            let cost = CostDefinition<Input, UInt>.edge { [6, 2, 1][$0] }
            let plan = input.planner(from: 1, to: 0, using: .lpaStar(weight: cost))
            #expect(plan.distance() == 3)
            #expect(plan.path()?.edges == [1, 2])
            plan.setCost(nil, for: 1)
            #expect(plan.path()?.edges == [0])
            plan.moveGoal(to: 2)
            #expect(plan.distance() == nil)
            plan.restoreCost(for: 1)
            #expect(plan.distance() == 2)
            plan.moveGoal(to: 0)
            #expect(plan.path()?.edges == [1, 2])
            #expect(!input.reopened)
        }

        @Test func switchingToForwardSearchKeepsRowsFromReverseRepairs() {
            let input = Input()
            let large = 9_007_199_254_740_992.0
            let cost = CostDefinition<Input, Double>.edge { [large + 2, 1, large][$0] }
            let plan = input.planner(from: 1, to: 0, using: .dStarLite(weight: .nonnegative(cost)))
            #expect(plan.distance() == large)
            #expect(plan.path()?.edges == [1, 2])
            plan.setCost(nil, for: 2)
            #expect(plan.path()?.edges == [0])
            plan.restoreCost(for: 2)
            plan.moveStart(to: 2)
            #expect(plan.path()?.edges == [2])
            #expect(!input.reopened)
        }
    }
#endif
