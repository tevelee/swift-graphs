#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    import Graphs
    import Testing

    struct WelshPowellWorkTests {
        private final class Slots: MutablePropertyMap {
            var values: [Int: Int] = [:]
            var reads = 0
            var writes = 0

            subscript(vertex: Int) -> Int? {
                get {
                    reads += 1
                    return values[vertex]
                }
                set {
                    writes += 1
                    values[vertex] = newValue
                }
            }
        }

        @Test func aCliqueDoesNotRequireRepeatedColorLookups() {
            let size = 40
            var graph = InlineGraph<Int, SimpleEdge<Int>>()
            for a in 0 ..< size {
                for b in (a + 1) ..< size { graph.addEdge(from: a, to: b) }
            }
            var slots = Slots()
            let summary = graph.colorGraph(storingIn: &slots, using: .welshPowell())
            #expect(summary.isProper && summary.colorCount == size)
            #expect(graph.vertices().compactMap { slots.values[$0] } == Array(0 ..< size))
            #expect(slots.reads == 0)
            #expect(slots.writes <= 2 * size)
        }

        @Test func classesMatchFirstFitInStableDegreeOrder() {
            for mask in 0 ..< 512 {
                var graph = InlineGraph<Int, SimpleEdge<Int>>()
                let listing = [2, 0, 3, 1]
                for vertex in listing { graph.addVertex(vertex) }
                var neighbors = [Set<Int>](repeating: [], count: listing.count)
                for bit in 0 ..< 9 where mask & (1 << bit) != 0 {
                    let source = bit / 3
                    let target = bit % 3
                    graph.addEdge(from: source, to: target)
                    if source == 0 { graph.addEdge(from: source, to: target) }
                    neighbors[source].insert(target)
                    neighbors[target].insert(source)
                }

                // Choose a color per vertex independently of the algorithm's class passes.
                var expected: [Int: Int] = [:]
                for vertex in listing.sorted(by: { neighbors[$0].count > neighbors[$1].count }) {
                    let taken = Set(neighbors[vertex].compactMap { expected[$0] })
                    expected[vertex] = (0 ... taken.count).first { !taken.contains($0) }
                }
                let actual = graph.colorGraph(using: .welshPowell())
                #expect(actual.vertexColors == expected, "mask \(mask)")
            }
        }

        @Test func stableClassesKeepAssignmentAndSkipOrder() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2), (2, 3), (3, 0), (0, 1)])
            var slots = Slots()
            let observed = slots
            var events: [String] = []
            let summary = graph.colorGraph(
                storingIn: &slots,
                using: .welshPowell().observing { event in
                    switch event {
                        case .colorAssigned(let vertex, let color):
                            #expect(observed.values[vertex] == color)
                            events.append("assign \(vertex) to \(color)")
                        case .vertexSkipped(let vertex, _):
                            events.append("skip \(vertex)")
                        case .edgeExamined(let edge):
                            events.append("\(edge.source) → \(edge.destination)")
                        default: break
                    }
                }
            )
            #expect(summary.isProper && summary.colorCount == 2)
            #expect(
                events == [
                    "assign 0 to 0", "1 → 2", "2 → 3", "assign 2 to 0", "3 → 0",
                    "assign 1 to 1", "3 → 0", "assign 3 to 1", "skip 2", "skip 3",
                ]
            )
        }
    }
#endif
