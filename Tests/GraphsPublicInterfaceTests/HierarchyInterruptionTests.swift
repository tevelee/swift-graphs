#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import Graphs
    import Testing

    struct HierarchyInterruptionTests {
        @Test func cancelledQueriesIncludeIdentityRoutes() async throws {
            try await Task {
                let graph = WeightedGraph<Int, UInt> { (0, 1, 1) }
                let view = try graph.withTaskCancellation { $0 }
                let hierarchy = view.contractionHierarchy(weight: .uniform(UInt(1)))
                let ordinary = graph.contractionHierarchy(weight: .value)
                withUnsafeCurrentTask { $0?.cancel() }
                #expect(hierarchy.shortestPath(from: 0, to: 0) == nil)
                #expect(hierarchy.shortestDistance(from: 0, to: 0) == nil)
                #expect(ordinary.shortestPath(from: 0, to: 0)?.vertices == [0])
                #expect(ordinary.shortestDistance(from: 0, to: 0) == 0)
            }.value
        }

        private struct Stop: Hashable {
            let id: Int
            var cancelOnComparison = false
            var cancelOnHash = false

            static func == (lhs: Self, rhs: Self) -> Bool {
                if lhs.cancelOnComparison || rhs.cancelOnComparison { withUnsafeCurrentTask { $0?.cancel() } }
                return lhs.id == rhs.id
            }

            func hash(into hasher: inout Hasher) {
                if cancelOnHash { withUnsafeCurrentTask { $0?.cancel() } }
                hasher.combine(id)
            }
        }

        @Test(arguments: [false, true])
        func identityComparisonCanCancel(distanceOnly: Bool) async throws {
            try await Task {
                let origin = Stop(id: 0)
                let graph = WeightedGraph<Stop, UInt> { (origin, Stop(id: 1), 1) }
                let view = try graph.withTaskCancellation { $0 }
                let hierarchy = view.contractionHierarchy(weight: .uniform(UInt(1)))
                let target = Stop(id: 0, cancelOnComparison: true)
                if distanceOnly {
                    #expect(hierarchy.shortestDistance(from: origin, to: target) == nil)
                } else {
                    #expect(hierarchy.shortestPath(from: origin, to: target) == nil)
                }
                #expect(Task.isCancelled)
            }.value
        }

        @Test func forwardOnlyQueryNeedsNoBackwardSeed() async throws {
            try await Task {
                // A large prefix forces travel-order addition. The cheaper route
                // reaches the goal after a more expensive direct entry is queued.
                let a = Stop(id: 0)
                let b = Stop(id: 1)
                let c = Stop(id: 2)
                let d = Stop(id: 3)
                let prefix = Double(1 << 53)
                let graph = WeightedGraph<Stop, Double> {
                    (a, b, prefix)
                    (b, d, 8)
                    (b, c, 1)
                    (c, d, 1)
                }
                let view = try graph.withTaskCancellation { $0 }
                let hierarchy = view.contractionHierarchy(weight: .init { edge, _ in Nonnegative(graph[edge]) })
                // The caller's goal is used for equality only. The forward
                // costs and predecessors are keyed by captured vertices.
                let goal = Stop(id: 3, cancelOnHash: true)
                #expect(hierarchy.shortestDistance(from: a, to: goal) == prefix)
                #expect(hierarchy.shortestPath(from: a, to: goal)?.vertices == [a, b, c, d])
                #expect(!Task.isCancelled)
            }.value
        }

        private final class Probe {
            var additions = 0
            var comparisons = 0
            var keepShortcutProbes = false
            var interruptAddition = false
            var interruptComparison = false
            var minimumComparedAmount = 0
        }

        private struct Toll: AdditiveArithmetic, Comparable {
            let amount: Int
            let probe: Probe?

            static var zero: Self { Self(amount: 0, probe: nil) }
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.amount == rhs.amount }
            static func < (lhs: Self, rhs: Self) -> Bool {
                if let probe = lhs.probe, rhs.probe != nil, probe.interruptComparison, lhs.amount >= probe.minimumComparedAmount {
                    probe.comparisons += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                return lhs.amount < rhs.amount
            }
            static func + (lhs: Self, rhs: Self) -> Self {
                if let probe = rhs.probe, probe.interruptAddition {
                    probe.additions += 1
                    withUnsafeCurrentTask { $0?.cancel() }
                }
                // Only comparisons between original parallel arcs should interrupt unpacking.
                return Self(amount: lhs.amount + rhs.amount, probe: rhs.probe?.keepShortcutProbes == true ? rhs.probe : nil)
            }
            static func - (lhs: Self, rhs: Self) -> Self {
                Self(amount: lhs.amount - rhs.amount, probe: nil)
            }
        }

        @Test(arguments: [false, true], [false, true])
        func meetingAtQueueMinimumSkipsRemainingRow(backward: Bool, freeLink: Bool) async throws {
            try await Task {
                // Meet at 1, either at the endpoint or one free link away.
                // Every edge beyond it costs 3 and cannot improve the meeting.
                let graph = WeightedGraph<Int, Int> {
                    for i in -1 ... 0 { (backward ? i + 1 : i, backward ? i : i + 1, 1) }
                    if freeLink { (backward ? -2 : 1, backward ? 1 : -2, 0) }
                    for i in 2 ... 33 { (backward ? i : 1, backward ? 1 : i, 3) }
                }
                let probe = Probe()
                let view = try graph.withTaskCancellation { $0 }
                let hierarchy = view.contractionHierarchy(
                    weight: .init { edge, _ in
                        let cost = graph[edge]
                        return Nonnegative(Toll(amount: cost, probe: cost == 3 ? probe : nil))
                    },
                    vertexRank: { $0 }
                )
                var route = freeLink ? [-1, 0, 1, -2] : [-1, 0, 1]
                if backward { route.reverse() }
                let start = route[0]
                let end = route[route.count - 1]
                probe.interruptAddition = true
                #expect(hierarchy.shortestDistance(from: start, to: end)?.amount == 2)
                #expect(hierarchy.shortestPath(from: start, to: end)?.vertices == route)
                #expect(probe.additions == 0)
                #expect(!Task.isCancelled)
            }.value
        }

        @Test func ordinaryPreparationFinishesWhenShortcutPricingCancelsTheTask() async {
            await Task {
                let graph = WeightedGraph<Int, Int> {
                    (0, 1, 1)
                    (1, 2, 1)
                    (0, 2, 3)
                }
                let probe = Probe()
                probe.interruptAddition = true
                let hierarchy = graph.contractionHierarchy(
                    weight: .init { edge, _ in Nonnegative(Toll(amount: graph[edge], probe: probe)) },
                    vertexRank: { $0 == 1 ? -1 : $0 }
                )
                #expect(Task.isCancelled)
                #expect(hierarchy.shortestPath(from: 0, to: 2)?.vertices == [0, 1, 2])
                #expect(hierarchy.shortestDistance(from: 0, to: 2)?.amount == 2)
            }.value
        }

        enum PreparationStep: CaseIterable {
            case parallelEdges, shortcutCost, witnessBound, witnessRow
        }

        @Test(arguments: PreparationStep.allCases, [false, true])
        func stopDuringPreparation(step: PreparationStep, automatic: Bool) async throws {
            try await Task {
                // Score vertex 1 first. In the witness case the alternative
                // edges leave 0 directly and never pass through 1.
                let graph = WeightedGraph<Int, Int>(vertices: [1, 0]) {
                    if step == .witnessRow { (1, 2, 1) }
                    (0, 1, 1)
                    for i in 2 ... 65 {
                        (step == .witnessRow ? 0 : 1, step == .parallelEdges ? 2 : i, 1)
                    }
                }
                let probe = Probe()
                probe.interruptAddition = step == .shortcutCost || step == .witnessRow
                probe.interruptComparison = !probe.interruptAddition
                probe.keepShortcutProbes = step == .witnessBound
                probe.minimumComparedAmount = step == .witnessBound ? 2 : 1
                let view = try graph.withTaskCancellation { $0 }
                let rank: ((Int) -> Int)? = automatic ? nil : { $0 == 1 ? -1 : $0 }
                _ = view.contractionHierarchy(
                    weight: .init { edge, _ in
                        let observed = step != .witnessRow || graph.source(of: edge) == 0 && graph.destination(of: edge) != 1
                        return Nonnegative(Toll(amount: 1, probe: observed ? probe : nil))
                    },
                    vertexRank: rank
                )
                #expect(Task.isCancelled)
                #expect(probe.additions + probe.comparisons == 1)
            }.value
        }

        @Test(arguments: [false, true], [false, true])
        func stopInsideCapturedRows(backward: Bool, distanceOnly: Bool) async throws {
            try await Task {
                let graph = WeightedGraph<Int, Int> {
                    for i in 1 ... 64 { (backward ? i : 0, backward ? 0 : i, 1) }
                }
                let probe = Probe()
                let view = try graph.withTaskCancellation { $0 }
                let hierarchy = view.contractionHierarchy(
                    weight: .nonnegative(.uniform(Toll(amount: 1, probe: probe))),
                    vertexRank: { $0 }
                )
                probe.interruptAddition = true
                let source = backward ? 64 : 0
                let target = backward ? 0 : 64
                if distanceOnly {
                    #expect(hierarchy.shortestDistance(from: source, to: target) == nil)
                } else {
                    #expect(hierarchy.shortestPath(from: source, to: target) == nil)
                }
                #expect(probe.additions == 1)
            }.value
        }

        @Test(arguments: [false, true])
        func stopInsideShortcutRows(backward: Bool) async throws {
            try await Task {
                // Contract all middle vertices before either endpoint, so only
                // the 32 shortcuts are eligible for upward relaxation at 0.
                let graph = WeightedGraph<Int, Int> {
                    for i in 1 ... 32 {
                        (backward ? i : 0, -i, 1)
                        (-i, backward ? 0 : i, 1)
                    }
                }
                let probe = Probe()
                probe.keepShortcutProbes = true
                let view = try graph.withTaskCancellation { $0 }
                let hierarchy = view.contractionHierarchy(
                    weight: .nonnegative(.uniform(Toll(amount: 1, probe: probe))),
                    vertexRank: { $0 }
                )
                probe.keepShortcutProbes = false
                probe.interruptAddition = true
                #expect(hierarchy.shortestDistance(from: backward ? 32 : 0, to: backward ? 0 : 32) == nil)
                #expect(probe.additions == 1)
            }.value
        }

        @Test func stopSelectingParallelEdgesInsideAShortcut() async throws {
            try await Task {
                let graph = WeightedGraph<Int, Int> {
                    for cost in 1 ... 64 { (0, 1, cost) }
                    (1, 2, 1)
                }
                let probe = Probe()
                let view = try graph.withTaskCancellation { $0 }
                let hierarchy = view.contractionHierarchy(
                    weight: .init { edge, _ in Nonnegative(Toll(amount: graph[edge], probe: probe)) },
                    vertexRank: { $0 == 1 ? 0 : 1 }
                )
                probe.interruptComparison = true
                #expect(hierarchy.shortestPath(from: 0, to: 2) == nil)
                #expect(probe.comparisons == 1)
            }.value
        }
    }
#endif
