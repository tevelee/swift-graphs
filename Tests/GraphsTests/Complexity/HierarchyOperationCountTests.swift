import Testing

@testable import Graphs

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    struct HierarchyOperationCountTests {
        // Count distance additions without instrumenting the priority queue or
        // asking the hierarchy to expose its internal witness searches.
        private final class Counter: Codable {
            var additions = 0
        }

        private struct Distance: Comparable, AdditiveArithmetic, Codable {
            let value: Int
            let counter: Counter?

            static var zero: Self { Self(value: 0, counter: nil) }
            static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
            static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }

            static func + (lhs: Self, rhs: Self) -> Self {
                let counter = lhs.counter ?? rhs.counter
                counter?.additions += 1
                return Self(value: lhs.value + rhs.value, counter: counter)
            }

            static func - (lhs: Self, rhs: Self) -> Self {
                Self(value: lhs.value - rhs.value, counter: lhs.counter ?? rhs.counter)
            }
        }

        private final class Visits {
            var hashed: Set<Int> = []
        }

        private struct Stop: Hashable {
            let id: Int
            let visits: Visits

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
            func hash(into hasher: inout Hasher) {
                visits.hashed.insert(id)
                hasher.combine(id)
            }
        }

        @Test func forwardOnlyUnpackingSkipsLoopIndex() throws {
            let visits = Visits()
            let a = Stop(id: 0, visits: visits)
            let b = Stop(id: 1, visits: visits)
            let c = Stop(id: 2, visits: visits)
            let graph = WeightedGraph<Stop, Double> {
                (a, b, Double(1 << 53))
                (b, c, 1)
            }
            typealias Index = ContractionHierarchy<WeightedGraph<Stop, Double>, Nonnegative<Double>>
            let hierarchy = graph.contractionHierarchy(weight: .nonnegative(.value))
            let ab = try #require(hierarchy.input.cheapestArc(from: a, to: b))
            let bc = try #require(hierarchy.input.cheapestArc(from: b, to: c))
            let predecessors: [Stop: Index.CHEdge] = [b: .original(ab), c: .original(bc)]
            visits.hashed.removeAll()
            let route = hierarchy.buildPath(from: a, to: c, meetingVertex: c, fwdPred: predecessors, bwdPred: nil)
            // Backtracking ends at a. Only b and c need predecessor lookups.
            #expect(!visits.hashed.contains(a.id))
            #expect(route?.vertices == [a, b, c])
        }

        @Test func overlappingShortcutsKeepTheFirstPositionAfterEachLoop() throws {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 1)
                (1, 2, 0)
                (2, 1, 0)
                (1, 3, 0)
                (3, 1, 0)
                (1, 4, 1)
            }
            let hierarchy = graph.contractionHierarchy(weight: .value, vertexRank: { $0 == 1 ? -1 : $0 })
            // Force both halves to unpack through 1 so the walk visits it three times.
            // 0 → 1 → 2 → 1 → 3 → 1 → 4 must reduce to 0 → 1 → 4.
            let route = try #require(
                hierarchy.buildPath(
                    from: 0,
                    to: 4,
                    meetingVertex: 2,
                    fwdPred: [2: .shortcut(from: 0, .init(target: 2, weight: 1, via: 1))],
                    bwdPred: [
                        2: .shortcut(from: 2, .init(target: 3, weight: 0, via: 1)),
                        3: .shortcut(from: 3, .init(target: 4, weight: 1, via: 1)),
                    ]
                )
            )
            #expect(route.vertices == [0, 1, 4])
            #expect(route.edges.map { graph[$0] } == [1, 1])
        }

        @Test(arguments: [16, 64, 256], [false, true])
        func separateRoundedCostsPreserveUpwardQueries(length: Int, mixed: Bool) {
            let visits = Visits()
            func stop(_ id: Int) -> Stop { Stop(id: id, visits: visits) }
            let graph = WeightedGraph<Stop, Double> {
                for i in 0 ..< length { (stop(i), stop(i + 1), 0.25) }
                if mixed {
                    (stop(-1), stop(-2), Double(1 << 53))
                    (stop(-2), stop(-3), 1)
                }
            }
            // Contract from the center out. Only the endpoints and their
            // immediate neighbors are needed for a distance-only query.
            let hierarchy = graph.contractionHierarchy(
                weight: .nonnegative(.value),
                vertexRank: { abs(2 * $0.id - length) }
            )
            visits.hashed.removeAll()
            #expect(hierarchy.shortestDistance(from: stop(0), to: stop(length)) == Double(length) / 4)
            #expect(visits.hashed.count <= 4)
        }

        @Test(arguments: [2, 3, 32])
        func currentSnapshotsReuseShortcutCosts(length: Int) {
            let graph = WeightedGraph<Int, UInt> {
                for i in 0 ..< length { (i, i + 1, 1) }
            }
            let counter = Counter()
            let cost = Distance(value: 1, counter: counter)
            // Contract in travel order, leaving the source until last.
            // Every shortcut after the first depends on an earlier shortcut.
            let hierarchy = graph.contractionHierarchy(weight: .nonnegative(.uniform(cost)), vertexRank: { $0 == 0 ? length + 1 : $0 })
            let saved = hierarchy.snapshot()
            #expect(saved.shortcuts.count == length - 1)
            counter.additions = 0
            let restored = ContractionHierarchy.restore(from: saved, graph: graph, weight: .nonnegative(.uniform(cost)))
            #expect(counter.additions == 0)
            #expect(restored.shortestDistance(from: 0, to: length)?.value == length)
            #expect(restored.shortestPath(from: 0, to: length)?.vertices == Array(0 ... length))
        }

        @Test(arguments: [3, 4, 17, 64], [false, true])
        func eachAcceptedContractionPricesItsShortcutOnce(size: Int, automatic: Bool) {
            let graph = WeightedGraph<Int, UInt> {
                for vertex in 0 ..< size { (vertex, (vertex + 1) % size, 1) }
            }
            let counter = Counter()
            let order: ((Int) -> Int)? = automatic ? nil : { $0 }
            let hierarchy = graph.contractionHierarchy(
                weight: .nonnegative(.uniform(Distance(value: 1, counter: counter))),
                vertexRank: order
            )

            // A directed cycle has only one candidate per vertex and no detours.
            // Each contraction preserves the cycle until two vertices remain.
            let initialPriorities = automatic ? size : 0
            #expect(counter.additions <= initialPriorities + size - 2)
            #expect(hierarchy.shortestDistance(from: 0, to: size - 1)?.value == size - 1)
            #expect(hierarchy.shortestPath(from: 0, to: size - 1)?.vertices == Array(0 ..< size))
        }
    }
#endif
