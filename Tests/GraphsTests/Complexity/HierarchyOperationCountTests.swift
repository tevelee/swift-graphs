import Graphs
import Testing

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

        @Test func currentSnapshotsReuseShortcutCosts() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 1, 1)
                (1, 2, 1)
            }
            let counter = Counter()
            let cost = Distance(value: 1, counter: counter)
            let hierarchy = graph.contractionHierarchy(weight: .nonnegative(.uniform(cost)), vertexRank: { $0 == 1 ? 0 : 1 })
            let saved = hierarchy.snapshot()
            #expect(saved.shortcuts.count == 1)
            counter.additions = 0
            let restored = ContractionHierarchy.restore(from: saved, graph: graph, weight: .nonnegative(.uniform(cost)))
            #expect(counter.additions == 0)
            #expect(restored.shortestDistance(from: 0, to: 2)?.value == 2)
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
