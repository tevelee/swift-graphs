import Graphs
import Testing

struct SavedRowInterruptionTests {
    private final class Vertex: Hashable {
        var comparing = false
        var comparisons = 0
        var stop: Int?
        var lateHashes = 0

        static func == (lhs: Vertex, rhs: Vertex) -> Bool {
            if lhs.comparing {
                lhs.comparisons += 1
                if lhs.comparisons == lhs.stop { withUnsafeCurrentTask { $0?.cancel() } }
            }
            return lhs === rhs
        }

        func hash(into hasher: inout Hasher) {
            if Task.isCancelled { lateHashes += 1 }
            hasher.combine(ObjectIdentifier(self))
        }
    }

    @Test func interruptedSnapshotSkipsTheNextDictionaryAccess() async throws {
        func run(stop: Int?) throws -> Int {
            let start = Vertex()
            start.stop = stop
            let graph = LazyIncidenceGraph(neighbors: { (_: Vertex) -> [Vertex] in [] })
                .induced(by: [start])
                .orderingOutgoingEdges { _, _ in false }
            let view = try graph.withTaskCancellation { $0 }
            let saved = view.shortestPaths(
                from: start,
                using: .bfs().recordingAllPredecessors().observing { event in
                    if case .vertexFinished = event { start.comparing = true }
                }
            )
            start.comparing = false
            #expect(Task.isCancelled == (stop != nil))
            #expect(start.lateHashes == 0, "Interrupted at comparison \(stop ?? 0)")
            if stop == nil {
                #expect(saved.isComplete && saved.distance(to: start) == .finite(0))
            } else {
                #expect(!saved.isComplete && saved.distances.isEmpty && saved.predecessors.isEmpty)
            }
            return start.comparisons
        }

        // Sweep every comparison after the visit, independent of dictionary bucket layout.
        let comparisons = try run(stop: nil)
        try #require(comparisons > 0)
        for stop in 1 ... comparisons {
            _ = try await Task { try run(stop: stop) }.value
        }
    }
}
