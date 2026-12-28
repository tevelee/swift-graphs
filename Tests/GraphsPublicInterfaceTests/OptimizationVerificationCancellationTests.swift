import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    struct OptimizationVerificationCancellationTests {
        private struct Key: Hashable {
            let id: Int
            var interrupts = false

            static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

            func hash(into hasher: inout Hasher) {
                if interrupts { withUnsafeCurrentTask { $0?.cancel() } }
                hasher.combine(id)
            }
        }

        // The loop violates the declared partition. Checking its destination interrupts the task.
        private struct Jobs: BipartiteGraph, VertexListGraph, IncidenceGraph {
            func leftPartition() -> [Key] { [Key(id: 0)] }
            func rightPartition() -> [Key] { [Key(id: 1)] }
            func vertices() -> [Key] { leftPartition() + rightPartition() }
            var vertexCount: Int { 2 }
            func partition(of vertex: Key) -> BipartitePartition? { vertex.id == 0 ? .left : .right }
            func outgoingEdges(of vertex: Key) -> [Int] { vertex.id == 0 ? [0] : [] }
            func source(of edge: Int) -> Key? { Key(id: 0) }
            func destination(of edge: Int) -> Key? { Key(id: 0, interrupts: true) }
        }

        @Test func interruptedPartitionLookup() async throws {
            try await Task {
                let jobs = Jobs()
                let result = try #require(MatchingResult(matchingEdges: [], in: jobs))
                let completed = try? jobs.withTaskCancellation { view in
                    #expect(throws: CancellationError.self) { try result.verify(in: view) }
                    return true
                }
                #expect(completed == nil)
                #expect(throws: VerificationError.invalidPartition) { try result.verify(in: jobs) }
            }.value
        }

        @Test func interruptedTerminalLookup() async {
            await Task {
                let source = Key(id: 0)
                let sink = Key(id: 1)
                let missing = Key(id: 2, interrupts: true)
                let graph = InlineGraph(edges: [(source, sink)])
                let result = graph.flow(from: source, to: sink).maximum(capacity: .uniform(1))
                let completed = try? graph.withTaskCancellation { view in
                    #expect(throws: CancellationError.self) {
                        try result.verify(in: view, from: source, to: missing, capacity: .uniform(1))
                    }
                    return true
                }
                #expect(completed == nil)
                #expect(throws: VerificationError.invalidTerminals) {
                    try result.verify(in: graph, from: source, to: missing, capacity: .uniform(1))
                }
            }.value
        }
    }
#endif
