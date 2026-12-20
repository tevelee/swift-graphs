#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    struct PlannerAnswerCancellationTests {
        private final class Vertex: Hashable {
            var onHash: (() -> Void)?
            var onMatch: (() -> Void)?

            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
                onHash?()
            }

            static func == (lhs: Vertex, rhs: Vertex) -> Bool {
                guard lhs === rhs else { return false }
                lhs.onMatch?()
                return true
            }
        }

        enum Repair: CaseIterable {
            case reverse, travelOrder, lifelong
        }

        @MainActor
        @Test(arguments: Repair.allCases, [false, true])
        func cachedRead(_ repair: Repair, path: Bool) async throws {
            let start = Vertex()
            let via = Vertex()
            let goal = Vertex()
            // Adding one to 2^53 forces D* Lite to accumulate in travel order.
            let suffix = repair == .travelOrder ? 9_007_199_254_740_992.0 : 2.0
            let input = WeightedGraph<Vertex, Double> {
                (start, via, 1)
                (via, goal, suffix)
            }
            let bridge = try #require(input.outgoingEdges(of: via).first)
            let graph = try input.withTaskCancellation { $0 }
            let distance: () -> Double?
            let route: () -> [Vertex]?
            let close: () -> Void
            if repair == .lifelong {
                let plan = graph.planner(from: start, to: goal, using: .lpaStar(weight: .nonnegative(.value)))
                distance = plan.distance
                route = { plan.path()?.vertices }
                close = { plan.setCost(nil, for: bridge) }
            } else {
                let plan = graph.planner(from: start, to: goal, using: .dStarLite(weight: .nonnegative(.value)))
                distance = plan.distance
                route = { plan.path()?.vertices }
                close = { plan.setCost(nil, for: bridge) }
            }

            #expect(distance() == 1 + suffix)
            await Task { @MainActor in
                let cancel: () -> Void = { withUnsafeCurrentTask { $0?.cancel() } }
                switch repair {
                    case .reverse: start.onHash = cancel
                    case .lifelong: goal.onHash = cancel
                    case .travelOrder: start.onMatch = cancel
                }
                if path { #expect(route() == nil) } else { #expect(distance() == nil) }
                #expect(Task.isCancelled)
                start.onHash = nil
                goal.onHash = nil
                start.onMatch = nil
            }.value
            #expect(route() == [start, via, goal])
            close()
            #expect(distance() == nil)
        }

        @MainActor
        @Test func interruptedForwardCostIsNotCached() async throws {
            let start = Vertex()
            let via = Vertex()
            let goal = Vertex()
            let large = 9_007_199_254_740_992.0
            let input = WeightedGraph<Vertex, Double> {
                (start, via, 1)
                (via, goal, large)
            }
            let bridge = try #require(input.outgoingEdges(of: via).first)
            let graph = try input.withTaskCancellation { $0 }
            var reachedGoal = false
            let plan = graph.planner(
                from: start,
                to: goal,
                using: .dStarLite(weight: .nonnegative(.value)).observing(.vertexExamined) { vertex in
                    if vertex === goal { reachedGoal = true }
                }
            )
            #expect(plan.distance() == large)

            // Repeat the same refresh and interrupt the final goal lookup after reconstruction.
            var reads = 0
            plan.restoreCost(for: bridge)
            reachedGoal = false
            goal.onHash = { if reachedGoal { reads += 1 } }
            #expect(plan.distance() == large)
            goal.onHash = nil
            try #require(reads > 0)

            plan.restoreCost(for: bridge)
            reachedGoal = false
            await Task { @MainActor in
                goal.onHash = {
                    guard reachedGoal else { return }
                    reads -= 1
                    if reads == 0 { withUnsafeCurrentTask { $0?.cancel() } }
                }
                #expect(plan.distance() == nil)
                goal.onHash = nil
                #expect(Task.isCancelled)
            }.value
            reachedGoal = false
            #expect(plan.path()?.vertices == [start, via, goal])
            #expect(reachedGoal)
            reachedGoal = false
            #expect(plan.distance() == large)
            #expect(!reachedGoal)
        }
    }
#endif
