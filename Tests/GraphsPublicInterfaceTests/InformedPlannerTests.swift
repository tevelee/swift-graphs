#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing
    @Test func informedPlannerRekeysPendingWorkAfterMoving() throws {
        let graph = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
            (5, 2, 3)
            (5, 1, 4)
        }
        var repaired: [Int] = []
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

    @MainActor
    @Test(arguments: [false, true], [false, true])
    func interruptedPlannerPriorities(lifelong: Bool, moving: Bool) async throws {
        let input = WeightedGraph<Int, UInt> {
            (0, 1, 1)
            (1, 2, 1)
            (5, 2, 3)
            (5, 1, 4)
            (6, 2, 6)
            (7, 2, 7)
        }
        let graph = try input.withTaskCancellation { $0 }
        let link = try #require(input.outgoingEdges(of: moving ? 5 : 0).first { $0.destination == (moving ? 2 : 1) })
        var armed = false
        var estimates = 0
        var examined: [Int] = []
        func estimate(_: Int, _: Int) -> UInt {
            if armed {
                estimates += 1
                // Moving reprioritizes pending vertices. Editing first queues an
                // inconsistent vertex and then validates its priority on removal.
                if estimates == (moving ? 1 : 2) { withUnsafeCurrentTask { $0?.cancel() } }
            }
            return 0
        }

        let distance: () -> UInt?
        let move: () -> Void
        let close: () -> Void
        let restore: () -> Void
        if lifelong {
            let plan = graph.reversed().planner(
                from: 2,
                to: 0,
                using: .lpaStar(weight: .value, heuristic: estimate).observing(.vertexExamined) { examined.append($0) }
            )
            distance = plan.distance
            move = { plan.moveGoal(to: 5) }
            close = { plan.setCost(nil, for: link) }
            restore = { plan.restoreCost(for: link) }
        } else {
            let plan = graph.planner(
                from: 0,
                to: 2,
                using: .dStarLite(weight: .value, heuristic: estimate).observing(.vertexExamined) { examined.append($0) }
            )
            distance = plan.distance
            move = { plan.moveStart(to: 5) }
            close = { plan.setCost(nil, for: link) }
            restore = { plan.restoreCost(for: link) }
        }

        if moving { close() }
        #expect(distance() == 2)
        if !moving { close() }
        examined.removeAll()
        armed = true
        await Task { @MainActor in
            if moving { move() } else { #expect(distance() == nil) }
            #expect(Task.isCancelled)
        }.value
        armed = false
        #expect(estimates == (moving ? 1 : 2))
        #expect(examined.isEmpty)
        #expect(distance() == (moving ? 5 : nil))
        restore()
        #expect(distance() == (moving ? 3 : 2))
    }
#endif
