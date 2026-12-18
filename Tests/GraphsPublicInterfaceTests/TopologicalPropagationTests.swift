import Graphs
import Testing

struct TopologicalPropagationTests {
    private struct Diamond: TopologicallyOrderedGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>
        var visit: (Int) -> Void = { _ in }
        var topologicalOrder: LazyMapCollection<[Int], Int> {
            [0, 2, 1, 3, 4].lazy.map { vertex in
                visit(vertex)
                return vertex
            }
        }
        var vertexCount: Int { 5 }
        func vertices() -> Range<Int> { 0 ..< 5 }
        func source(of edge: SimpleEdge<Int>) -> Int? { edge.source }
        func destination(of edge: SimpleEdge<Int>) -> Int? { edge.destination }
        func outgoingEdges(of v: Int) -> [SimpleEdge<Int>] {
            let targets = [[1, 2], [3], [3], [], []]
            return targets[v].map { SimpleEdge(source: v, destination: $0) }
        }
        func outDegree(of v: Int) -> Int { outgoingEdges(of: v).count }
    }

    @Test func seedsPrecedeAllContributionsAndOrderIsStable() throws {
        let graph = Diamond()
        var seeds: [Int] = []
        var edges: [Int] = []
        let result = graph.propagated(
            initial: { v in
                seeds.append(v)
                return String(v)
            },
            along: { value, edge in
                edges.append(edge.source)
                return value
            },
            combining: +
        )
        #expect(seeds == Array(graph.topologicalOrder))
        #expect(edges == [0, 0, 2, 1])
        #expect(result == [0: "0", 1: "10", 2: "20", 3: "32010", 4: "4"])
        let labels: [Int: Int?]? = graph.propagated(initial: { _ in nil }, along: { _, _ in nil }, combining: { _, _ in nil })
        let complete = try #require(labels)
        #expect(complete.count == 5)
        #expect(complete.values.allSatisfy { $0 == nil })
    }

    @Test func callerOwnedSeedsAndThrowingUpdates() {
        let graph = Diamond()
        var counts = IndexedPropertyMap<Int, Int>(count: 5, repeating: 0)
        counts[0] = 1
        counts[2] = 2
        let finished = graph.propagate(storingIn: &counts, along: { value, _ in value }, combining: +)
        #expect(finished)
        #expect(graph.vertices().map { counts[$0] } == [1, 1, 3, 4, 0])
        enum Stop: Error { case halt }
        #expect(throws: Stop.self) {
            try graph.propagate(
                storingIn: &counts,
                along: { value, edge in
                    if edge.destination == 2 { throw Stop.halt }
                    return value
                },
                combining: +
            )
        }
        #expect(counts[1] == 2)
        #expect(counts[2] == 3)
    }

    @Test func cancellationStopsBeforeTheNextContribution() async {
        let result = await Task {
            var sends = 0
            var merges = 0
            do {
                try Diamond().withTaskCancellation { graph in
                    _ = graph.propagated(
                        initial: { _ in 1 },
                        along: { n, _ in
                            sends += 1
                            withUnsafeCurrentTask { $0?.cancel() }
                            return n
                        },
                        combining: { a, b in
                            merges += 1
                            return a + b
                        }
                    )
                }
            } catch is CancellationError {
                return sends == 1 && merges == 0
            } catch { return false }
            return false
        }.value
        #expect(result)
    }

    private final class Labels: MutablePropertyMap {
        var values = [1, 0, 0, 0, 0]
        var steps: [String] = []
        let stop: Int

        init(stop: Int) { self.stop = stop }

        func record(_ step: String) {
            steps.append(step)
            if steps.count == stop { withUnsafeCurrentTask { $0?.cancel() } }
        }

        subscript(key: Int) -> Int {
            get {
                record("read \(key)")
                return values[key]
            }
            set {
                values[key] = newValue
                record("write \(key)")
            }
        }
    }

    @Test(arguments: 1 ... 10)
    func cancellationPreservesOnlyCompletedWrites(stop: Int) async {
        await Task {
            let trace = Labels(stop: stop)
            var labels = trace
            let graph = Diamond { trace.record("vertex \($0)") }
            let result = try? graph.withTaskCancellation { view in
                let complete = view.propagate(
                    storingIn: &labels,
                    along: { value, edge in
                        trace.record("extend \(edge.destination)")
                        return value
                    },
                    combining: { a, b in
                        trace.record("combine")
                        return a + b
                    }
                )
                #expect(!complete)
                return complete
            }
            #expect(result == nil)
            let steps = [
                "vertex 0", "read 0",
                "extend 1", "read 1", "combine", "write 1",
                "extend 2", "read 2", "combine", "write 2",
            ]
            #expect(trace.steps == Array(steps.prefix(stop)))
            #expect(labels.values == [1, stop >= 6 ? 1 : 0, stop >= 10 ? 1 : 0, 0, 0])
        }.value
    }

    @Test func cancelledSeedDoesNotPullAnotherVertex() async {
        await Task {
            var visited: [Int] = []
            let graph = Diamond { visited.append($0) }
            try? graph.withTaskCancellation { view in
                let labels: [Int: Int]? = view.propagated(
                    initial: { _ in
                        withUnsafeCurrentTask { $0?.cancel() }
                        return 1
                    },
                    along: { value, _ in value },
                    combining: +
                )
                #expect(labels == nil)
            }
            #expect(visited == [0])
        }.value
    }

    @Test func ordinaryPropagationIgnoresTaskCancellation() async {
        await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            var labels = Labels(stop: 1)
            let complete = Diamond().propagate(storingIn: &labels, along: { value, _ in value }, combining: +)
            #expect(complete)
            #expect(labels.values == [1, 1, 1, 2, 0])
        }.value
    }
}
