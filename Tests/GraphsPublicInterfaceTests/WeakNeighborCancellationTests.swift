import Graphs
import Testing

struct WeakNeighborCancellationTests {
    private struct Key: Hashable {
        let id: Int
        let input: Input

        func hash(into hasher: inout Hasher) {
            if id == 1 && Task.isCancelled { input.late += 1 }
            if id == 0 && input.interrupt { withUnsafeCurrentTask { $0?.cancel() } }
            hasher.combine(id)
        }

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    }

    private final class Input: IncidenceGraph, VertexListGraph {
        typealias VertexDescriptor = Key
        typealias EdgeDescriptor = Int

        var cancelWhileRecording = false
        var reads = 0
        var cancel = false
        var interrupt = false
        var late = 0

        func key(_ id: Int) -> Key { Key(id: id, input: self) }
        func vertices() -> [Key] { [key(0), key(1)] }
        func outgoingEdges(of vertex: Key) -> [Int] {
            interrupt = cancelWhileRecording
            return vertex.id == 0 ? [0] : []
        }
        func source(of edge: Int) -> Key? { key(0) }
        func destination(of edge: Int) -> Key? {
            reads += 1
            interrupt = cancel
            return key(1)
        }
    }

    @MainActor
    @Test func aCancelledSourceLookupSkipsTheReverseUpdate() async throws {
        let input = Input()
        let checked = try input.withTaskCancellation { $0 }
        await Task { @MainActor in
            input.cancel = true
            let neighbors = checked.weakNeighborIndex()
            #expect(Task.isCancelled)
            #expect(neighbors.isEmpty)
            #expect(input.late == 0)
        }.value
        input.cancel = false
        input.interrupt = false
        let retry = checked.weakNeighborIndex()
        #expect(retry[input.key(0)] == [input.key(1)])
        #expect(retry[input.key(1)] == [input.key(0)])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
        @MainActor
        @Test func cancellingTheObservationIndexSkipsTheDestination() async throws {
            let input = Input()
            let checked = try input.withTaskCancellation { $0 }
            await Task { @MainActor in
                input.cancelWhileRecording = true
                _ = checked.coloring(using: .greedy().observing(.edgeExamined) { _ in })
                #expect(Task.isCancelled)
                #expect(input.reads == 0)
            }.value
        }
    #endif
}
