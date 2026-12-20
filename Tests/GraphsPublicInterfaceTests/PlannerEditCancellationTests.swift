#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    import Graphs
    import Testing

    struct PlannerEditCancellationTests {
        enum Repair: CaseIterable {
            case reverse, travelOrder, lifelong
        }

        enum Interruption: CaseIterable {
            case beforeEdit, duringLookup
        }

        @MainActor
        @Test(arguments: Repair.allCases, Interruption.allCases)
        func editsSurviveAnUnavailableEndpoint(_ repair: Repair, _ interruption: Interruption) async throws {
            // A large suffix exercises the cached forward search in D* Lite.
            let suffix = repair == .travelOrder ? 9_007_199_254_740_992.0 : 2.0
            let input = WeightedGraph<Int, Double> {
                (0, 1, 1)
                (1, 2, suffix)
                (0, 2, suffix + 4)
            }
            let bridge = try #require(input.outgoingEdges(of: 1).first)
            var interrupt = false
            let graph = try input.withTaskCancellation { $0 }.filterVertices { _ in
                if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                return true
            }
            let distance: () -> Double?
            let route: () -> [Int]?
            let close: @MainActor () -> Void
            let restore: @MainActor () -> Void
            if repair == .lifelong {
                let plan = graph.planner(from: 0, to: 2, using: .lpaStar(weight: .nonnegative(.value)))
                distance = plan.distance
                route = { plan.path()?.vertices }
                close = { plan.setCost(nil, for: bridge) }
                restore = { plan.restoreCost(for: bridge) }
            } else {
                let plan = graph.planner(from: 0, to: 2, using: .dStarLite(weight: .nonnegative(.value)))
                distance = plan.distance
                route = { plan.path()?.vertices }
                close = { plan.setCost(nil, for: bridge) }
                restore = { plan.restoreCost(for: bridge) }
            }

            func edit(_ apply: @escaping @MainActor () -> Void) async {
                await Task { @MainActor in
                    if interruption == .beforeEdit { withUnsafeCurrentTask { $0?.cancel() } }
                    interrupt = true
                    apply()
                    interrupt = false
                    #expect(Task.isCancelled)
                }.value
            }

            #expect(distance() == 1 + suffix)
            await edit(close)
            #expect(route() == [0, 2])
            #expect(distance() == suffix + 4)

            // Establish the closed state independently so a missed closure cannot mask a missed restoration.
            close()
            #expect(distance() == suffix + 4)
            await edit(restore)
            #expect(distance() == 1 + suffix)
            #expect(route() == [0, 1, 2])
        }
    }
#endif
