import Testing

@testable import Graphs

struct RowSourceCancellationTests {
    // The public cancellation view already discards the interrupted element.
    // Return it here to exercise the row iterator's own check before starting a search.
    private struct Input: VertexListGraph, TaskCancellableGraph {
        typealias VertexDescriptor = Int
        typealias EdgeDescriptor = Never
        static let checksTaskCancellation = true

        func vertices() -> LazyMapSequence<Range<Int>, Int> {
            (0 ..< 2).lazy.map { vertex in
                if vertex == 1 { withUnsafeCurrentTask { $0?.cancel() } }
                return vertex
            }
        }
    }

    @Test func interruptedSourceDoesNotStartAnotherSearch() async {
        await Task {
            var started: [Int] = []
            let rows = RowSources(Input(), using: ()) { _, vertex in
                started.append(vertex)
                return vertex
            }
            #expect(Array(rows) == [0])
            #expect(Task.isCancelled)
            #expect(started == [0])
        }.value
    }
}
