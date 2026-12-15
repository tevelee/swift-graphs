import Graphs
import Testing

struct TopologicalPropagationTests {
    private struct Diamond: TopologicallyOrderedGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = SimpleEdge<Int>
        var topologicalOrder: [Int] { [0, 2, 1, 3, 4] }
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
        #expect(seeds == graph.topologicalOrder)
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
}
