import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    struct YenOperationCountTests {
        private final class Counter {
            var additions = 0
        }

        private struct Distance: Comparable, AdditiveArithmetic {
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

        private static func grid(side: Int) -> CountedGraph {
            var arcs: [(Int, Int)] = []
            for y in 0 ..< side {
                for x in 0 ..< side {
                    let vertex = y * side + x
                    if x + 1 < side { arcs += [(vertex, vertex + 1), (vertex + 1, vertex)] }
                    if y + 1 < side { arcs += [(vertex, vertex + side), (vertex + side, vertex)] }
                }
            }
            return CountedGraph(vertices: side * side, arcs: arcs)
        }

        @Test func spurSearchesHeadForTheDestination() {
            let side = 20
            let graph = Self.grid(side: side)
            let counter = Counter()
            let cost = CostDefinition<CountedGraph, Nonnegative<Distance>> { edge, _ in
                Nonnegative(Distance(value: 1 + edge * 31 % 17, counter: counter))
            }
            let paths = graph.kShortestPaths(from: 0, to: side * side - 1, k: 10, using: .yen(weight: cost))
            #expect(paths.count == 10)
            // Unguided searches from every spur need more than 220,000.
            #expect(counter.additions < 60_000)
        }

        @Test func spurSearchesPriceEachEdgeOnce() {
            let side = 12
            let graph = Self.grid(side: side)
            let paths = graph.kShortestPaths(from: 0, to: side * side - 1, k: 20, using: .yen(weight: graph.weight { UInt(1 + $0 % 5) }))
            #expect(paths.count == 20)
            // One price per edge for the first path and one for the entire ranking that follows.
            #expect(Dictionary(grouping: graph.costs, by: { $0 }).values.allSatisfy { $0.count <= 2 })
        }
    }
#endif
