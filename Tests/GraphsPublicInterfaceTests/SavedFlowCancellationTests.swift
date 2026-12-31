import Graphs
import Testing

struct SavedFlowCancellationTests {
    enum Lookup: CaseIterable {
        case sent, residual, crossing
    }

    private final class Trace {
        var interruptAt: Lookup?
        var laterHashes = 0
    }

    // Equal descriptors let us identify which saved entry the verifier reads
    // without depending on dictionary order or the number of hash collisions.
    private struct Vertex: Hashable {
        let id: Int
        let trace: Trace
        var entry: Lookup?

        static func == (lhs: Self, rhs: Self) -> Bool {
            guard lhs.id == rhs.id else { return false }
            if let stop = lhs.trace.interruptAt, lhs.entry == stop || rhs.entry == stop {
                withUnsafeCurrentTask { $0?.cancel() }
            }
            return true
        }

        func hash(into hasher: inout Hasher) {
            if Task.isCancelled { trace.laterHashes += 1 }
            hasher.combine(id)
        }
    }

    @Test(arguments: Lookup.allCases)
    func interruptedSavedLookupStopsBeforeAnotherHash(lookup: Lookup) async throws {
        try await Task {
            let trace = Trace()
            let source = Vertex(id: 0, trace: trace)
            let sink = Vertex(id: 1, trace: trace)
            let graph = InlineGraph(edges: [(source, sink)])
            func saved(_ entry: Lookup) -> SimpleEdge<Vertex> {
                SimpleEdge(source: Vertex(id: 0, trace: trace, entry: entry), destination: sink)
            }
            let flow = MaximumFlowResult(
                flowValue: 1,
                edgeFlows: [saved(.sent): 1],
                residualCapacities: [saved(.residual): 0],
                cutEdges: [saved(.crossing)],
                sourceSideVertices: [source],
                sinkSideVertices: [sink]
            )
            trace.interruptAt = lookup
            let completed = try? graph.withTaskCancellation { view in
                #expect(throws: CancellationError.self) {
                    try flow.verify(in: view, from: source, to: sink, capacity: .uniform(1))
                }
                return true
            }
            #expect(completed == nil)
            #expect(trace.laterHashes == 0)

            // Plain graphs continue to work in a cancelled task.
            try flow.verify(in: graph, from: source, to: sink, capacity: .uniform(1))
            #expect(trace.laterHashes > 0)
        }.value
    }
}
